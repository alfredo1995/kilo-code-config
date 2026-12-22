// KiloCodeSetup.cs — Kilo Code Setup 2.0 (Aplicativo Desktop Nativo Windows Forms)
// Compativel com C# 5.0 / .NET Framework 4.x (csc.exe integrado no Windows 10/11 x64)
// Sem dependencias externas, sem servidor web, sem localhost, sem envio de dados externos.

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Security.Principal;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace KiloCodeSetup
{
    static class Program
    {
        [STAThread]
        static int Main()
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            bool isAdmin = false;
            try
            {
                WindowsIdentity id = WindowsIdentity.GetCurrent();
                WindowsPrincipal principal = new WindowsPrincipal(id);
                isAdmin = principal.IsInRole(WindowsBuiltInRole.Administrator);
            }
            catch { }

            string tempDir = null;
            try
            {
                bool hasEmbeddedBackup = false;
                tempDir = ExtractEmbeddedResources(out hasEmbeddedBackup);
                if (string.IsNullOrEmpty(tempDir))
                {
                    MessageBox.Show(
                        "Falha ao extrair os recursos embutidos do instalador.",
                        "Kilo Code Setup 2.0 - Erro",
                        MessageBoxButtons.OK,
                        MessageBoxIcon.Error);
                    return 1;
                }

                Application.Run(new MainForm(tempDir, isAdmin, hasEmbeddedBackup));
                return 0;
            }
            catch (Exception ex)
            {
                MessageBox.Show(
                    "Erro fatal: " + ex.Message,
                    "Kilo Code Setup 2.0 - Erro",
                    MessageBoxButtons.OK,
                    MessageBoxIcon.Error);
                return 1;
            }
            finally
            {
                SafeDeleteDirectory(tempDir);
            }
        }

        static string ExtractEmbeddedResources(out bool hasEmbeddedBackup)
        {
            hasEmbeddedBackup = false;
            string tempDir = Path.Combine(Path.GetTempPath(), "KiloSetup-" + Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(tempDir);
            string fullRoot = Path.GetFullPath(tempDir) + Path.DirectorySeparatorChar;

            try
            {
                Assembly asm = Assembly.GetExecutingAssembly();
                using (Stream zipStream = asm.GetManifestResourceStream("config.zip"))
                {
                    if (zipStream == null)
                    {
                        throw new Exception("Recurso embutido config.zip nao encontrado no executavel.");
                    }

                    using (ZipArchive archive = new ZipArchive(zipStream, ZipArchiveMode.Read))
                    {
                        foreach (ZipArchiveEntry entry in archive.Entries)
                        {
                            string normalized = entry.FullName.Replace('/', Path.DirectorySeparatorChar);
                            string destPath = Path.GetFullPath(Path.Combine(tempDir, normalized));

                            if (!destPath.StartsWith(fullRoot, StringComparison.OrdinalIgnoreCase))
                            {
                                throw new Exception("Caminho invalido no pacote embutido: " + entry.FullName);
                            }

                            if (string.IsNullOrEmpty(entry.Name))
                            {
                                Directory.CreateDirectory(destPath);
                            }
                            else
                            {
                                string parent = Path.GetDirectoryName(destPath);
                                if (!string.IsNullOrEmpty(parent))
                                {
                                    Directory.CreateDirectory(parent);
                                }
                                entry.ExtractToFile(destPath, true);
                            }
                        }
                    }
                }

                // Edicao pessoal opcional (somente quando compilada com -PersonalBackupEnc)
                using (Stream encStream = asm.GetManifestResourceStream("backup.enc"))
                {
                    if (encStream != null)
                    {
                        string encDest = Path.Combine(tempDir, "backup.enc");
                        using (FileStream fs = File.Create(encDest))
                        {
                            encStream.CopyTo(fs);
                        }
                        hasEmbeddedBackup = true;
                    }
                }

                return tempDir;
            }
            catch
            {
                SafeDeleteDirectory(tempDir);
                throw;
            }
        }

        static void SafeDeleteDirectory(string path)
        {
            if (string.IsNullOrEmpty(path) || !Directory.Exists(path)) return;
            try
            {
                Directory.Delete(path, true);
            }
            catch { }
        }
    }

    public class MainForm : Form
    {
        private readonly string _tempDir;
        private readonly bool _isAdmin;
        private readonly bool _hasEmbeddedBackup;
        private readonly string _kiloGlobalDir;
        private readonly string _backupRoot;

        private readonly Color _navy = Color.FromArgb(0, 51, 102);
        private readonly Color _navyDark = Color.FromArgb(0, 34, 68);
        private readonly Color _accent = Color.FromArgb(0, 120, 215);
        private readonly Color _bgLight = Color.FromArgb(243, 244, 246);
        private readonly Color _okGreen = Color.FromArgb(21, 128, 61);
        private readonly Color _warnAmber = Color.FromArgb(180, 83, 9);
        private readonly Color _errRed = Color.FromArgb(185, 28, 28);

        private TabControl _tabControl;
        private ProgressBar _progressBar;
        private Label _statusLabel;
        private TextBox _logBox;
        private Button _btnRun;
        private Button _btnCancel;
        private Button _btnClearLog;
        private Button _btnOpenVsCode;

        // Tab 0: Welcome & Detection
        private Label _kpiAgents;
        private Label _kpiCommands;
        private Label _kpiMcps;
        private Label _kpiCost;
        private Label _envSummaryLabel;
        private ListView _detectList;

        // Tab 1: Install options
        private CheckBox _chkSkipDeps;
        private CheckBox _chkSkipVsCode;
        private CheckBox _chkIncludeDocker;
        private CheckBox _chkRestorePersonal;
        private TextBox _txtFsRoot;
        private Label _lblInstallSummary;

        // Tab 2: Repair & Update
        private Label _lblRepairStatus;
        private RadioButton _rbRepairUpdate;
        private RadioButton _rbRepairReinstall;
        private RadioButton _rbRepairSyncLocal;

        // Tab 3: Backup & Restore
        private CheckBox _chkBackupIncludeSecrets;
        private ListBox _lstBackups;
        private Label _lblBackupCount;

        // Tab 4: Doctor
        private CheckBox _chkDoctorHandshake;
        private ListView _doctorList;
        private Label _lblDoctorTotals;

        // Tab 5: Credentials
        private ListView _credList;
        private Label _lblCredEdition;

        private Process _activeProcess;
        private volatile bool _isRunning = false;
        private volatile bool _cancelRequested = false;
        private int _currentStepCount = 0;
        private int _totalStepsEstimate = 1;

        public MainForm(string tempDir, bool isAdmin, bool hasEmbeddedBackup)
        {
            _tempDir = tempDir;
            _isAdmin = isAdmin;
            _hasEmbeddedBackup = hasEmbeddedBackup;
            _kiloGlobalDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".config", "kilo");
            _backupRoot = Path.Combine(_kiloGlobalDir, "backups");

            InitializeUI();
            this.Shown += MainForm_Shown;
        }

        private async void MainForm_Shown(object sender, EventArgs e)
        {
            Log("Kilo Code Setup 2.0 iniciado (modo desktop nativo offline-ready).");
            if (_hasEmbeddedBackup)
            {
                Log("[INFO] Edicao pessoal detectada: backup.enc criptografado embutido disponivel.");
            }
            RefreshBackupList();
            await RunDetectionAsync();
        }

        private void InitializeUI()
        {
            this.Text = "Kilo Code Setup 2.0 — Instalador e Gerenciador (Windows x64)";
            this.Size = new Size(1020, 720);
            this.MinimumSize = new Size(880, 620);
            this.StartPosition = FormStartPosition.CenterScreen;
            this.BackColor = _bgLight;
            this.Font = new Font("Segoe UI", 9F, FontStyle.Regular);
            this.Icon = SystemIcons.Shield;

            TableLayoutPanel rootLayout = new TableLayoutPanel();
            rootLayout.Dock = DockStyle.Fill;
            rootLayout.ColumnCount = 1;
            rootLayout.RowCount = 3;
            rootLayout.RowStyles.Add(new RowStyle(SizeType.Absolute, 68F));
            rootLayout.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
            rootLayout.RowStyles.Add(new RowStyle(SizeType.Absolute, 168F));
            this.Controls.Add(rootLayout);

            // Header
            Panel header = new Panel();
            header.Dock = DockStyle.Fill;
            header.Size = new Size(1004, 68);
            header.BackColor = _navy;
            header.Padding = new Padding(18, 10, 18, 10);

            Label lblTitle = new Label();
            lblTitle.Text = "Kilo Code Setup 2.0";
            lblTitle.Font = new Font("Segoe UI", 16.5F, FontStyle.Bold);
            lblTitle.ForeColor = Color.White;
            lblTitle.AutoSize = true;
            lblTitle.Location = new Point(18, 10);
            header.Controls.Add(lblTitle);

            Label lblSubtitle = new Label();
            lblSubtitle.Text = "Instalador portatil, autossuficiente e seguro para Windows 10/11 x64"
                + (_hasEmbeddedBackup ? "  •  Edicao Pessoal" : "  •  Edicao Generica");
            lblSubtitle.Font = new Font("Segoe UI", 8.5F, FontStyle.Regular);
            lblSubtitle.ForeColor = Color.FromArgb(200, 220, 240);
            lblSubtitle.AutoSize = true;
            lblSubtitle.Location = new Point(20, 41);
            header.Controls.Add(lblSubtitle);

            _btnOpenVsCode = new Button();
            _btnOpenVsCode.Text = "Abrir VS Code";
            _btnOpenVsCode.Size = new Size(124, 30);
            _btnOpenVsCode.Location = new Point(header.Width - 144, 19);
            _btnOpenVsCode.Anchor = AnchorStyles.Top | AnchorStyles.Right;
            _btnOpenVsCode.BackColor = _accent;
            _btnOpenVsCode.ForeColor = Color.White;
            _btnOpenVsCode.FlatStyle = FlatStyle.Flat;
            _btnOpenVsCode.FlatAppearance.BorderSize = 0;
            _btnOpenVsCode.Font = new Font("Segoe UI", 9F, FontStyle.Bold);
            _btnOpenVsCode.Cursor = Cursors.Hand;
            _btnOpenVsCode.Click += BtnOpenVsCode_Click;
            header.Controls.Add(_btnOpenVsCode);

            Label lblAdmin = new Label();
            lblAdmin.Text = _isAdmin ? "Administrador" : "Usuario padrao";
            lblAdmin.Font = new Font("Segoe UI", 8F, FontStyle.Bold);
            lblAdmin.ForeColor = _isAdmin ? Color.FromArgb(187, 247, 208) : Color.FromArgb(254, 243, 199);
            lblAdmin.AutoSize = true;
            lblAdmin.Anchor = AnchorStyles.Top | AnchorStyles.Right;
            lblAdmin.Location = new Point(header.Width - 260, 27);
            header.Controls.Add(lblAdmin);

            rootLayout.Controls.Add(header, 0, 0);

            // Tabs
            _tabControl = new TabControl();
            _tabControl.Dock = DockStyle.Fill;
            _tabControl.Padding = new Point(12, 6);
            _tabControl.Font = new Font("Segoe UI", 9F, FontStyle.Regular);
            _tabControl.SelectedIndexChanged += TabControl_SelectedIndexChanged;
            rootLayout.Controls.Add(_tabControl, 0, 1);

            CreateWelcomeTab();
            CreateInstallTab();
            CreateRepairTab();
            CreateBackupTab();
            CreateDoctorTab();
            CreateCredentialsTab();

            // Footer
            Panel footer = new Panel();
            footer.Dock = DockStyle.Fill;
            footer.BackColor = Color.White;
            footer.Padding = new Padding(16, 8, 16, 10);

            Panel footerBorder = new Panel();
            footerBorder.Dock = DockStyle.Top;
            footerBorder.Height = 1;
            footerBorder.BackColor = Color.FromArgb(209, 213, 219);
            footer.Controls.Add(footerBorder);

            TableLayoutPanel footerLayout = new TableLayoutPanel();
            footerLayout.Dock = DockStyle.Fill;
            footerLayout.ColumnCount = 4;
            footerLayout.RowCount = 3;
            footerLayout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
            footerLayout.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 96F));
            footerLayout.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 96F));
            footerLayout.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 118F));
            footerLayout.RowStyles.Add(new RowStyle(SizeType.Absolute, 32F));
            footerLayout.RowStyles.Add(new RowStyle(SizeType.Absolute, 12F));
            footerLayout.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
            footerLayout.Padding = new Padding(0, 6, 0, 0);

            _statusLabel = new Label();
            _statusLabel.Text = "Pronto. Selecione uma aba e clique em Executar.";
            _statusLabel.TextAlign = ContentAlignment.MiddleLeft;
            _statusLabel.Dock = DockStyle.Fill;
            _statusLabel.ForeColor = Color.FromArgb(55, 65, 81);
            footerLayout.Controls.Add(_statusLabel, 0, 0);

            _btnClearLog = new Button();
            _btnClearLog.Text = "Limpar Log";
            _btnClearLog.Dock = DockStyle.Fill;
            _btnClearLog.Margin = new Padding(4, 2, 2, 2);
            _btnClearLog.FlatStyle = FlatStyle.Flat;
            _btnClearLog.FlatAppearance.BorderColor = Color.FromArgb(209, 213, 219);
            _btnClearLog.BackColor = Color.White;
            _btnClearLog.Click += delegate { _logBox.Clear(); };
            footerLayout.Controls.Add(_btnClearLog, 1, 0);

            _btnCancel = new Button();
            _btnCancel.Text = "Cancelar";
            _btnCancel.Dock = DockStyle.Fill;
            _btnCancel.Margin = new Padding(2, 2, 2, 2);
            _btnCancel.FlatStyle = FlatStyle.Flat;
            _btnCancel.FlatAppearance.BorderColor = Color.FromArgb(209, 213, 219);
            _btnCancel.BackColor = Color.White;
            _btnCancel.Enabled = false;
            _btnCancel.Click += BtnCancel_Click;
            footerLayout.Controls.Add(_btnCancel, 2, 0);

            _btnRun = new Button();
            _btnRun.Text = "Executar";
            _btnRun.Dock = DockStyle.Fill;
            _btnRun.Margin = new Padding(4, 2, 0, 2);
            _btnRun.BackColor = _accent;
            _btnRun.ForeColor = Color.White;
            _btnRun.FlatStyle = FlatStyle.Flat;
            _btnRun.FlatAppearance.BorderSize = 0;
            _btnRun.Font = new Font("Segoe UI", 9.5F, FontStyle.Bold);
            _btnRun.Cursor = Cursors.Hand;
            _btnRun.Click += BtnRun_Click;
            footerLayout.Controls.Add(_btnRun, 3, 0);

            _progressBar = new ProgressBar();
            _progressBar.Dock = DockStyle.Fill;
            _progressBar.Style = ProgressBarStyle.Continuous;
            _progressBar.Minimum = 0;
            _progressBar.Maximum = 100;
            _progressBar.Value = 0;
            _progressBar.Margin = new Padding(0, 2, 0, 4);
            footerLayout.Controls.Add(_progressBar, 0, 1);
            footerLayout.SetColumnSpan(_progressBar, 4);

            _logBox = new TextBox();
            _logBox.Multiline = true;
            _logBox.ReadOnly = true;
            _logBox.ScrollBars = ScrollBars.Vertical;
            _logBox.Dock = DockStyle.Fill;
            _logBox.Font = new Font("Consolas", 8.25F, FontStyle.Regular);
            _logBox.BackColor = Color.FromArgb(245, 246, 248);
            _logBox.ForeColor = Color.FromArgb(31, 41, 55);
            _logBox.BorderStyle = BorderStyle.FixedSingle;
            footerLayout.Controls.Add(_logBox, 0, 2);
            footerLayout.SetColumnSpan(_logBox, 4);

            footer.Controls.Add(footerLayout);
            rootLayout.Controls.Add(footer, 0, 2);

            UpdatePrimaryButtonLabel();
        }

        private Panel CreateKpiCard(string title, out Label valueLabel)
        {
            Panel card = new Panel();
            card.Dock = DockStyle.Fill;
            card.BackColor = Color.White;
            card.BorderStyle = BorderStyle.FixedSingle;
            card.Margin = new Padding(0, 0, 8, 8);
            card.Padding = new Padding(12, 8, 12, 8);

            Label lblTitle = new Label();
            lblTitle.Text = title.ToUpperInvariant();
            lblTitle.Font = new Font("Segoe UI", 7.25F, FontStyle.Bold);
            lblTitle.ForeColor = Color.FromArgb(107, 114, 128);
            lblTitle.AutoSize = true;
            lblTitle.Location = new Point(10, 8);
            card.Controls.Add(lblTitle);

            valueLabel = new Label();
            valueLabel.Text = "...";
            valueLabel.Font = new Font("Consolas", 15F, FontStyle.Bold);
            valueLabel.ForeColor = _navy;
            valueLabel.AutoSize = true;
            valueLabel.Location = new Point(10, 26);
            card.Controls.Add(valueLabel);

            return card;
        }

        private void CreateWelcomeTab()
        {
            TabPage tab = new TabPage("Bem-vindo & Deteccao");
            tab.BackColor = _bgLight;
            tab.Padding = new Padding(14);

            TableLayoutPanel layout = new TableLayoutPanel();
            layout.Dock = DockStyle.Fill;
            layout.ColumnCount = 1;
            layout.RowCount = 3;
            layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 70F));
            layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 42F));
            layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));

            TableLayoutPanel kpis = new TableLayoutPanel();
            kpis.Dock = DockStyle.Fill;
            kpis.ColumnCount = 4;
            kpis.RowCount = 1;
            for (int i = 0; i < 4; i++) kpis.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 25F));
            kpis.Controls.Add(CreateKpiCard("Agentes no Pacote", out _kpiAgents), 0, 0);
            kpis.Controls.Add(CreateKpiCard("Comandos Globais", out _kpiCommands), 1, 0);
            kpis.Controls.Add(CreateKpiCard("Servidores MCP", out _kpiMcps), 2, 0);
            kpis.Controls.Add(CreateKpiCard("Politica de Custo", out _kpiCost), 3, 0);
            layout.Controls.Add(kpis, 0, 0);

            _envSummaryLabel = new Label();
            _envSummaryLabel.Dock = DockStyle.Fill;
            _envSummaryLabel.BackColor = Color.White;
            _envSummaryLabel.BorderStyle = BorderStyle.FixedSingle;
            _envSummaryLabel.Padding = new Padding(10, 8, 10, 8);
            _envSummaryLabel.TextAlign = ContentAlignment.MiddleLeft;
            _envSummaryLabel.Text = "Aguardando deteccao do ambiente Windows...";
            layout.Controls.Add(_envSummaryLabel, 0, 1);

            _detectList = new ListView();
            _detectList.Dock = DockStyle.Fill;
            _detectList.View = View.Details;
            _detectList.FullRowSelect = true;
            _detectList.GridLines = true;
            _detectList.BackColor = Color.White;
            _detectList.Columns.Add("Componente", 240);
            _detectList.Columns.Add("Status", 120);
            _detectList.Columns.Add("Detalhes", 560);
            layout.Controls.Add(_detectList, 0, 2);

            tab.Controls.Add(layout);
            _tabControl.TabPages.Add(tab);
        }

        private void CreateInstallTab()
        {
            TabPage tab = new TabPage("Instalacao Completa");
            tab.BackColor = _bgLight;
            tab.Padding = new Padding(14);

            Panel card = new Panel();
            card.Dock = DockStyle.Fill;
            card.BackColor = Color.White;
            card.BorderStyle = BorderStyle.FixedSingle;
            card.Padding = new Padding(18);

            int y = 16;
            Label hdr = new Label();
            hdr.Text = "Configuracao da Instalacao Completa (Windows 10/11 x64)";
            hdr.Font = new Font("Segoe UI", 11F, FontStyle.Bold);
            hdr.ForeColor = _navy;
            hdr.AutoSize = true;
            hdr.Location = new Point(18, y);
            card.Controls.Add(hdr);
            y += 30;

            Label desc = new Label();
            desc.Text = "Todos os scripts, 20 agentes, 6 comandos, protocolo global, kilo.jsonc e model-selection.jsonc estao embutidos neste executavel.\n"
                + "Um backup automatico sera criado antes de alterar qualquer configuracao existente.";
            desc.ForeColor = Color.FromArgb(75, 85, 99);
            desc.Size = new Size(900, 38);
            desc.Location = new Point(18, y);
            card.Controls.Add(desc);
            y += 46;

            _chkSkipDeps = new CheckBox();
            _chkSkipDeps.Text = "Pular instalacao de dependencias CLI (Node.js, Git, GitHub CLI, Python, Wrangler)";
            _chkSkipDeps.AutoSize = true;
            _chkSkipDeps.Location = new Point(18, y);
            card.Controls.Add(_chkSkipDeps);
            y += 28;

            _chkSkipVsCode = new CheckBox();
            _chkSkipVsCode.Text = "Pular instalacao do VS Code e da extensao kilocode.kilo-code";
            _chkSkipVsCode.AutoSize = true;
            _chkSkipVsCode.Location = new Point(18, y);
            card.Controls.Add(_chkSkipVsCode);
            y += 28;

            _chkIncludeDocker = new CheckBox();
            _chkIncludeDocker.Text = "Incluir Docker Desktop via WinGet (opcional — requer reinicializacao e ~1 GB)";
            _chkIncludeDocker.AutoSize = true;
            _chkIncludeDocker.Location = new Point(18, y);
            card.Controls.Add(_chkIncludeDocker);
            y += 28;

            _chkRestorePersonal = new CheckBox();
            _chkRestorePersonal.Text = _hasEmbeddedBackup
                ? "Restaurar credenciais do backup.enc pessoal embutido (solicitara senha mestra)"
                : "Edicao generica: nenhum backup de credenciais esta embutido neste executavel";
            _chkRestorePersonal.Enabled = _hasEmbeddedBackup;
            _chkRestorePersonal.Checked = _hasEmbeddedBackup;
            _chkRestorePersonal.AutoSize = true;
            _chkRestorePersonal.Location = new Point(18, y);
            card.Controls.Add(_chkRestorePersonal);
            y += 38;

            Label lblFs = new Label();
            lblFs.Text = "Diretorio autorizado para o Filesystem MCP (menor privilegio):";
            lblFs.Font = new Font("Segoe UI", 9F, FontStyle.Bold);
            lblFs.AutoSize = true;
            lblFs.Location = new Point(18, y);
            card.Controls.Add(lblFs);
            y += 22;

            _txtFsRoot = new TextBox();
            _txtFsRoot.Text = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
            _txtFsRoot.Size = new Size(520, 25);
            _txtFsRoot.Location = new Point(18, y);
            card.Controls.Add(_txtFsRoot);

            Button btnBrowseFs = new Button();
            btnBrowseFs.Text = "Procurar...";
            btnBrowseFs.Size = new Size(100, 26);
            btnBrowseFs.Location = new Point(546, y - 1);
            btnBrowseFs.Click += delegate
            {
                using (FolderBrowserDialog fbd = new FolderBrowserDialog())
                {
                    fbd.SelectedPath = _txtFsRoot.Text;
                    if (fbd.ShowDialog(this) == DialogResult.OK)
                    {
                        _txtFsRoot.Text = fbd.SelectedPath;
                    }
                }
            };
            card.Controls.Add(btnBrowseFs);
            y += 42;

            _lblInstallSummary = new Label();
            _lblInstallSummary.Text = "Clique em 'Executar' no rodape para iniciar a instalacao completa.\n"
                + "O progresso real sera atualizado a cada etapa concluida por scripts\\install.ps1.";
            _lblInstallSummary.ForeColor = _navy;
            _lblInstallSummary.BackColor = Color.FromArgb(230, 240, 250);
            _lblInstallSummary.BorderStyle = BorderStyle.FixedSingle;
            _lblInstallSummary.Padding = new Padding(10);
            _lblInstallSummary.Size = new Size(880, 56);
            _lblInstallSummary.Location = new Point(18, y);
            _lblInstallSummary.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
            card.Controls.Add(_lblInstallSummary);

            tab.Controls.Add(card);
            _tabControl.TabPages.Add(tab);
        }

        private void CreateRepairTab()
        {
            TabPage tab = new TabPage("Reparacao & Atualizacao");
            tab.BackColor = _bgLight;
            tab.Padding = new Padding(14);

            Panel card = new Panel();
            card.Dock = DockStyle.Fill;
            card.BackColor = Color.White;
            card.BorderStyle = BorderStyle.FixedSingle;
            card.Padding = new Padding(18);

            int y = 16;
            Label hdr = new Label();
            hdr.Text = "Reparacao, Atualizacao e Reinstalacao Segura";
            hdr.Font = new Font("Segoe UI", 11F, FontStyle.Bold);
            hdr.ForeColor = _navy;
            hdr.AutoSize = true;
            hdr.Location = new Point(18, y);
            card.Controls.Add(hdr);
            y += 34;

            _rbRepairUpdate = new RadioButton();
            _rbRepairUpdate.Text = "Atualizar configuracoes globais (update.ps1) — preserva credenciais e cria backup antes";
            _rbRepairUpdate.Checked = true;
            _rbRepairUpdate.AutoSize = true;
            _rbRepairUpdate.Location = new Point(18, y);
            card.Controls.Add(_rbRepairUpdate);
            y += 30;

            _rbRepairReinstall = new RadioButton();
            _rbRepairReinstall.Text = "Reparacao completa (reexecuta install.ps1 de forma idempotente + validacao)";
            _rbRepairReinstall.AutoSize = true;
            _rbRepairReinstall.Location = new Point(18, y);
            card.Controls.Add(_rbRepairReinstall);
            y += 30;

            _rbRepairSyncLocal = new RadioButton();
            _rbRepairSyncLocal.Text = "Sincronizar somente arquivos ausentes/corrompidos e executar diagnostico rapido";
            _rbRepairSyncLocal.AutoSize = true;
            _rbRepairSyncLocal.Location = new Point(18, y);
            card.Controls.Add(_rbRepairSyncLocal);
            y += 42;

            _lblRepairStatus = new Label();
            _lblRepairStatus.Text = "Nenhuma verificacao de reparo executada nesta sessao.";
            _lblRepairStatus.ForeColor = Color.FromArgb(55, 65, 81);
            _lblRepairStatus.BackColor = Color.FromArgb(249, 250, 251);
            _lblRepairStatus.BorderStyle = BorderStyle.FixedSingle;
            _lblRepairStatus.Padding = new Padding(12);
            _lblRepairStatus.Size = new Size(880, 96);
            _lblRepairStatus.Location = new Point(18, y);
            _lblRepairStatus.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
            card.Controls.Add(_lblRepairStatus);

            tab.Controls.Add(card);
            _tabControl.TabPages.Add(tab);
        }

        private void CreateBackupTab()
        {
            TabPage tab = new TabPage("Backup & Restauracao");
            tab.BackColor = _bgLight;
            tab.Padding = new Padding(14);

            Panel card = new Panel();
            card.Dock = DockStyle.Fill;
            card.BackColor = Color.White;
            card.BorderStyle = BorderStyle.FixedSingle;
            card.Padding = new Padding(16);

            TableLayoutPanel layout = new TableLayoutPanel();
            layout.Dock = DockStyle.Fill;
            layout.ColumnCount = 2;
            layout.RowCount = 3;
            layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
            layout.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 210F));
            layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 32F));
            layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 26F));
            layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));

            _chkBackupIncludeSecrets = new CheckBox();
            _chkBackupIncludeSecrets.Text = "Incluir .env.local em texto puro (nao recomendado — prefira a aba Credenciais KENC2)";
            _chkBackupIncludeSecrets.Dock = DockStyle.Fill;
            layout.Controls.Add(_chkBackupIncludeSecrets, 0, 0);
            layout.SetColumnSpan(_chkBackupIncludeSecrets, 2);

            _lblBackupCount = new Label();
            _lblBackupCount.Text = "Backups encontrados em %USERPROFILE%\\.config\\kilo\\backups:";
            _lblBackupCount.Dock = DockStyle.Fill;
            _lblBackupCount.TextAlign = ContentAlignment.MiddleLeft;
            _lblBackupCount.Font = new Font("Segoe UI", 9F, FontStyle.Bold);
            _lblBackupCount.ForeColor = _navy;
            layout.Controls.Add(_lblBackupCount, 0, 1);
            layout.SetColumnSpan(_lblBackupCount, 2);

            _lstBackups = new ListBox();
            _lstBackups.Dock = DockStyle.Fill;
            _lstBackups.Font = new Font("Consolas", 9F);
            layout.Controls.Add(_lstBackups, 0, 2);

            FlowLayoutPanel buttons = new FlowLayoutPanel();
            buttons.Dock = DockStyle.Fill;
            buttons.FlowDirection = FlowDirection.TopDown;
            buttons.Padding = new Padding(8, 0, 0, 0);

            Button btnCreate = MakeSideButton("Criar Backup Agora");
            btnCreate.Click += async delegate { await RunBackupAsync(); };
            buttons.Controls.Add(btnCreate);

            Button btnRestore = MakeSideButton("Restaurar Selecionado");
            btnRestore.Click += async delegate { await RunRestoreSelectedAsync(); };
            buttons.Controls.Add(btnRestore);

            Button btnRefresh = MakeSideButton("Atualizar Lista");
            btnRefresh.Click += delegate { RefreshBackupList(); };
            buttons.Controls.Add(btnRefresh);

            Button btnOpenDir = MakeSideButton("Abrir Pasta Backups");
            btnOpenDir.Click += delegate
            {
                try
                {
                    if (!Directory.Exists(_backupRoot)) Directory.CreateDirectory(_backupRoot);
                    Process.Start(new ProcessStartInfo("explorer.exe", "\"" + _backupRoot + "\"") { UseShellExecute = true });
                }
                catch (Exception ex) { Log("[ERRO] " + ex.Message); }
            };
            buttons.Controls.Add(btnOpenDir);

            layout.Controls.Add(buttons, 1, 2);
            card.Controls.Add(layout);
            tab.Controls.Add(card);
            _tabControl.TabPages.Add(tab);
        }

        private void CreateDoctorTab()
        {
            TabPage tab = new TabPage("Diagnostico (Doctor)");
            tab.BackColor = _bgLight;
            tab.Padding = new Padding(14);

            TableLayoutPanel layout = new TableLayoutPanel();
            layout.Dock = DockStyle.Fill;
            layout.ColumnCount = 1;
            layout.RowCount = 2;
            layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 38F));
            layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));

            Panel topBar = new Panel();
            topBar.Dock = DockStyle.Fill;
            topBar.Size = new Size(970, 38);
            topBar.BackColor = Color.White;
            topBar.BorderStyle = BorderStyle.FixedSingle;

            _chkDoctorHandshake = new CheckBox();
            _chkDoctorHandshake.Text = "Executar handshake real JSON-RPC MCP (initialize + tools/list com timeout)";
            _chkDoctorHandshake.Checked = true;
            _chkDoctorHandshake.AutoSize = true;
            _chkDoctorHandshake.Location = new Point(10, 8);
            topBar.Controls.Add(_chkDoctorHandshake);

            _lblDoctorTotals = new Label();
            _lblDoctorTotals.Text = "Aguardando execucao...";
            _lblDoctorTotals.AutoSize = true;
            _lblDoctorTotals.Anchor = AnchorStyles.Top | AnchorStyles.Right;
            _lblDoctorTotals.Location = new Point(topBar.Width - 260, 10);
            _lblDoctorTotals.Font = new Font("Segoe UI", 8.5F, FontStyle.Bold);
            _lblDoctorTotals.ForeColor = _navy;
            topBar.Controls.Add(_lblDoctorTotals);

            layout.Controls.Add(topBar, 0, 0);

            _doctorList = new ListView();
            _doctorList.Dock = DockStyle.Fill;
            _doctorList.View = View.Details;
            _doctorList.FullRowSelect = true;
            _doctorList.GridLines = true;
            _doctorList.BackColor = Color.White;
            _doctorList.Columns.Add("Status", 100);
            _doctorList.Columns.Add("Componente", 260);
            _doctorList.Columns.Add("Detalhes / Correcao", 580);
            layout.Controls.Add(_doctorList, 0, 1);

            tab.Controls.Add(layout);
            _tabControl.TabPages.Add(tab);
        }

        private void CreateCredentialsTab()
        {
            TabPage tab = new TabPage("Credenciais (KENC2)");
            tab.BackColor = _bgLight;
            tab.Padding = new Padding(14);

            Panel card = new Panel();
            card.Dock = DockStyle.Fill;
            card.BackColor = Color.White;
            card.BorderStyle = BorderStyle.FixedSingle;
            card.Padding = new Padding(14);

            TableLayoutPanel layout = new TableLayoutPanel();
            layout.Dock = DockStyle.Fill;
            layout.ColumnCount = 2;
            layout.RowCount = 2;
            layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
            layout.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 230F));
            layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 48F));
            layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));

            _lblCredEdition = new Label();
            _lblCredEdition.Dock = DockStyle.Fill;
            _lblCredEdition.BackColor = Color.FromArgb(254, 243, 199);
            _lblCredEdition.BorderStyle = BorderStyle.FixedSingle;
            _lblCredEdition.Padding = new Padding(8, 6, 8, 6);
            _lblCredEdition.ForeColor = Color.FromArgb(120, 53, 15);
            _lblCredEdition.Text = "Criptografia autenticada KENC2 (AES-256-CBC + HMAC-SHA256 + PBKDF2 100k). "
                + "Processamento 100% local — nenhuma credencial e enviada para servidores externos ou linha de comando.";
            layout.Controls.Add(_lblCredEdition, 0, 0);
            layout.SetColumnSpan(_lblCredEdition, 2);

            _credList = new ListView();
            _credList.Dock = DockStyle.Fill;
            _credList.View = View.Details;
            _credList.FullRowSelect = true;
            _credList.GridLines = true;
            _credList.Columns.Add("Variavel / Origem", 260);
            _credList.Columns.Add("Status (Mascarado)", 340);
            layout.Controls.Add(_credList, 0, 1);

            FlowLayoutPanel buttons = new FlowLayoutPanel();
            buttons.Dock = DockStyle.Fill;
            buttons.FlowDirection = FlowDirection.TopDown;
            buttons.Padding = new Padding(8, 4, 0, 0);

            Button btnList = MakeSideButton("Listar Detectadas");
            btnList.Click += async delegate { await RunCredsCommandAsync("list"); };
            buttons.Controls.Add(btnList);

            Button btnValidate = MakeSideButton("Validar MCPs Auth");
            btnValidate.Click += async delegate { await RunCredsCommandAsync("validate"); };
            buttons.Controls.Add(btnValidate);

            Button btnBackupEnc = MakeSideButton("Gerar Backup .enc");
            btnBackupEnc.Click += async delegate { await RunEncryptedBackupAsync(); };
            buttons.Controls.Add(btnBackupEnc);

            Button btnRestoreEnc = MakeSideButton("Restaurar Arquivo .enc");
            btnRestoreEnc.Click += async delegate { await RunEncryptedRestoreAsync(null); };
            buttons.Controls.Add(btnRestoreEnc);

            if (_hasEmbeddedBackup)
            {
                Button btnRestoreEmbedded = MakeSideButton("Restaurar Embutido");
                btnRestoreEmbedded.BackColor = _navy;
                btnRestoreEmbedded.ForeColor = Color.White;
                btnRestoreEmbedded.Click += async delegate
                {
                    await RunEncryptedRestoreAsync(Path.Combine(_tempDir, "backup.enc"));
                };
                buttons.Controls.Add(btnRestoreEmbedded);
            }

            layout.Controls.Add(buttons, 1, 1);
            card.Controls.Add(layout);
            tab.Controls.Add(card);
            _tabControl.TabPages.Add(tab);
        }

        private Button MakeSideButton(string text)
        {
            Button b = new Button();
            b.Text = text;
            b.Size = new Size(198, 32);
            b.Margin = new Padding(0, 0, 0, 8);
            b.FlatStyle = FlatStyle.Flat;
            b.FlatAppearance.BorderColor = Color.FromArgb(209, 213, 219);
            b.BackColor = Color.FromArgb(249, 250, 251);
            b.Cursor = Cursors.Hand;
            return b;
        }

        private void TabControl_SelectedIndexChanged(object sender, EventArgs e)
        {
            UpdatePrimaryButtonLabel();
            if (_tabControl.SelectedIndex == 3) RefreshBackupList();
        }

        private void UpdatePrimaryButtonLabel()
        {
            if (_btnRun == null) return;
            switch (_tabControl.SelectedIndex)
            {
                case 0: _btnRun.Text = "Detectar"; break;
                case 1: _btnRun.Text = "Instalar"; break;
                case 2: _btnRun.Text = "Reparar"; break;
                case 3: _btnRun.Text = "Criar Backup"; break;
                case 4: _btnRun.Text = "Diagnosticar"; break;
                case 5: _btnRun.Text = "Listar"; break;
                default: _btnRun.Text = "Executar"; break;
            }
        }

        private void BtnOpenVsCode_Click(object sender, EventArgs e)
        {
            try
            {
                Process.Start(new ProcessStartInfo("code") { UseShellExecute = true });
            }
            catch (Exception ex)
            {
                MessageBox.Show("Nao foi possivel abrir o VS Code: " + ex.Message, "Aviso", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            }
        }

        private void BtnCancel_Click(object sender, EventArgs e)
        {
            _cancelRequested = true;
            _btnCancel.Enabled = false;
            try
            {
                if (_activeProcess != null && !_activeProcess.HasExited)
                {
                    ProcessStartInfo psi = new ProcessStartInfo("taskkill.exe", "/PID " + _activeProcess.Id + " /T /F");
                    psi.CreateNoWindow = true;
                    psi.UseShellExecute = false;
                    Process.Start(psi);
                    Log("[INFO] Operacao cancelada pelo usuario.");
                }
            }
            catch { }
        }

        private async void BtnRun_Click(object sender, EventArgs e)
        {
            if (_isRunning) return;
            switch (_tabControl.SelectedIndex)
            {
                case 0: await RunDetectionAsync(); break;
                case 1: await RunInstallAsync(); break;
                case 2: await RunRepairAsync(); break;
                case 3: await RunBackupAsync(); break;
                case 4: await RunDoctorAsync(); break;
                case 5: await RunCredsCommandAsync("list"); break;
            }
        }

        private void BeginOperation(string status, int totalSteps)
        {
            _isRunning = true;
            _cancelRequested = false;
            _currentStepCount = 0;
            _totalStepsEstimate = totalSteps > 0 ? totalSteps : 1;
            _btnRun.Enabled = false;
            _btnCancel.Enabled = true;
            _progressBar.Value = 0;
            _statusLabel.Text = status;
        }

        private void EndOperation(string status, int finalProgress)
        {
            _isRunning = false;
            _btnRun.Enabled = true;
            _btnCancel.Enabled = false;
            _progressBar.Value = Math.Max(0, Math.Min(100, finalProgress));
            _statusLabel.Text = status;
        }

        private void BumpProgress(string stepText)
        {
            if (this.InvokeRequired)
            {
                this.Invoke(new Action<string>(BumpProgress), stepText);
                return;
            }
            _currentStepCount++;
            int pct = (int)Math.Min(95, (_currentStepCount * 100.0) / _totalStepsEstimate);
            if (pct > _progressBar.Value) _progressBar.Value = pct;
            if (!string.IsNullOrEmpty(stepText)) _statusLabel.Text = stepText;
        }

        private async Task RunDetectionAsync()
        {
            BeginOperation("Detectando ambiente Windows real...", 10);
            try
            {
                int pkgAgents = CountFilesSafe(Path.Combine(_tempDir, "config", "agent"), "*.md");
                int pkgCommands = CountFilesSafe(Path.Combine(_tempDir, "config", "command"), "*.md");
                int pkgMcps = CountMcpsInJsonc(Path.Combine(_tempDir, "config", "kilo.jsonc"));

                _kpiAgents.Text = pkgAgents.ToString();
                _kpiCommands.Text = pkgCommands.ToString();
                _kpiMcps.Text = pkgMcps.ToString();
                _kpiCost.Text = "R$ 0,00";

                _envSummaryLabel.Text = "Usuario: " + Environment.UserName + " @ " + Environment.MachineName
                    + "   |   Windows: " + Environment.OSVersion.Version.ToString()
                    + "   |   Arquitetura: " + (Environment.Is64BitOperatingSystem ? "x64" : "x86")
                    + "   |   Privilegio: " + (_isAdmin ? "Administrador" : "Usuario padrao");

                List<string[]> rows = await Task.Run(delegate
                {
                    List<string[]> result = new List<string[]>();
                    string[] tools = { "node", "npm", "npx", "git", "gh", "python", "wrangler", "docker", "code" };
                    foreach (string tool in tools)
                    {
                        string ver;
                        bool ok = ProbeCli(tool, "--version", 2500, out ver);
                        result.Add(new string[] { "CLI: " + tool, ok ? "OK" : "AUSENTE", ok ? ver : "Nao encontrado no PATH" });
                    }

                    bool extOk = false;
                    string extOut;
                    if (ProbeCli("code", "--list-extensions", 5000, out extOut))
                    {
                        extOk = extOut.IndexOf("kilocode.kilo-code", StringComparison.OrdinalIgnoreCase) >= 0;
                    }
                    result.Add(new string[] { "Extensao kilocode.kilo-code", extOk ? "OK" : "AUSENTE", extOk ? "Instalada no VS Code" : "Sera instalada automaticamente" });

                    bool hasKilo = Directory.Exists(_kiloGlobalDir);
                    int localAg = CountFilesSafe(Path.Combine(_kiloGlobalDir, "agent"), "*.md");
                    int localCmd = CountFilesSafe(Path.Combine(_kiloGlobalDir, "command"), "*.md");
                    result.Add(new string[] {
                        "Config global ~/.config/kilo",
                        hasKilo ? "OK" : "PENDENTE",
                        hasKilo ? (localAg + " agentes, " + localCmd + " comandos") : "Ainda nao configurado neste perfil"
                    });

                    string ghOut;
                    bool ghAuth = ProbeCli("gh", "auth status", 3000, out ghOut) && ghOut.IndexOf("Logged in", StringComparison.OrdinalIgnoreCase) >= 0;
                    result.Add(new string[] { "GitHub CLI Auth", ghAuth ? "OK" : "OPCIONAL", ghAuth ? "Autenticado" : "Execute 'gh auth login' se desejar" });
                    return result;
                });

                _detectList.BeginUpdate();
                _detectList.Items.Clear();
                foreach (string[] r in rows)
                {
                    ListViewItem lvi = new ListViewItem(r[0]);
                    lvi.SubItems.Add(r[1]);
                    lvi.SubItems.Add(r[2]);
                    if (r[1] == "OK") lvi.ForeColor = _okGreen;
                    else if (r[1] == "AUSENTE" || r[1] == "PENDENTE") lvi.ForeColor = _warnAmber;
                    _detectList.Items.Add(lvi);
                }
                _detectList.EndUpdate();

                Log("Deteccao concluida: " + rows.Count + " itens verificados no computador local.");
                EndOperation("Deteccao concluida.", 100);
            }
            catch (Exception ex)
            {
                Log("[ERRO] " + ex.Message);
                EndOperation("Erro na deteccao.", 0);
            }
        }

        private async Task RunInstallAsync()
        {
            string scriptPath = Path.Combine(_tempDir, "scripts", "install.ps1");
            if (!File.Exists(scriptPath))
            {
                Log("[ERRO] Script install.ps1 nao encontrado no pacote embutido.");
                return;
            }

            List<string> argList = new List<string>();
            if (_chkSkipDeps.Checked) argList.Add("-SkipDependencies");
            if (_chkSkipVsCode.Checked) argList.Add("-SkipVSCode");
            if (_chkIncludeDocker.Checked) argList.Add("-IncludeDocker");
            string fsRoot = _txtFsRoot.Text.Trim();
            if (!string.IsNullOrEmpty(fsRoot))
            {
                argList.Add("-FilesystemRoot \"" + fsRoot.Replace("\"", "") + "\"");
            }

            BeginOperation("Executando instalacao completa...", 12);
            Log("Iniciando scripts\\install.ps1 " + string.Join(" ", argList.ToArray()));

            int code = await RunPowerShellScriptAsync(scriptPath, string.Join(" ", argList.ToArray()), null, null);
            if (_cancelRequested)
            {
                EndOperation("Instalacao cancelada.", _progressBar.Value);
                return;
            }

            if (code == 0 && _hasEmbeddedBackup && _chkRestorePersonal.Checked)
            {
                EndOperation("Restaurando credenciais pessoais...", 90);
                await RunEncryptedRestoreAsync(Path.Combine(_tempDir, "backup.enc"));
            }

            RefreshBackupList();
            if (code == 0)
            {
                _lblInstallSummary.Text = "Instalacao concluida com sucesso! Clique em 'Abrir VS Code' no topo ou execute o Diagnostico.";
                EndOperation("Instalacao concluida com sucesso.", 100);
            }
            else
            {
                _lblInstallSummary.Text = "Instalacao finalizada com codigo " + code + ". Consulte o log abaixo para detalhes.";
                EndOperation("Instalacao retornou codigo " + code + ".", _progressBar.Value);
            }
        }

        private async Task RunRepairAsync()
        {
            BeginOperation("Executando reparacao/atualizacao...", 8);
            int code = 0;

            if (_rbRepairReinstall.Checked)
            {
                code = await RunPowerShellScriptAsync(Path.Combine(_tempDir, "scripts", "install.ps1"), "", null, null);
            }
            else
            {
                code = await RunPowerShellScriptAsync(Path.Combine(_tempDir, "scripts", "update.ps1"), "", null, null);
            }

            if (!_cancelRequested)
            {
                Log("Validando integridade apos reparo...");
                await RunPowerShellScriptAsync(Path.Combine(_tempDir, "scripts", "doctor.ps1"), "-SkipMcpHandshake", null, null);
            }

            _lblRepairStatus.Text = code == 0
                ? "Reparacao/Atualizacao concluida em " + DateTime.Now.ToString("HH:mm:ss") + ". Verifique os detalhes no log abaixo."
                : "Reparacao retornou codigo " + code + ". Consulte o log abaixo.";
            EndOperation(code == 0 ? "Reparacao concluida." : "Reparacao com avisos.", code == 0 ? 100 : _progressBar.Value);
        }

        private async Task RunBackupAsync()
        {
            string args = _chkBackupIncludeSecrets.Checked ? "-IncludeSecrets" : "";
            BeginOperation("Criando backup local...", 3);
            int code = await RunPowerShellScriptAsync(Path.Combine(_tempDir, "scripts", "backup.ps1"), args, null, null);
            RefreshBackupList();
            EndOperation(code == 0 ? "Backup criado com sucesso." : "Falha no backup.", code == 0 ? 100 : 0);
        }

        private async Task RunRestoreSelectedAsync()
        {
            if (_lstBackups.SelectedItem == null)
            {
                MessageBox.Show("Selecione um backup na lista primeiro.", "Aviso", MessageBoxButtons.OK, MessageBoxIcon.Information);
                return;
            }
            string selected = _lstBackups.SelectedItem.ToString();
            if (selected.EndsWith(".enc", StringComparison.OrdinalIgnoreCase))
            {
                await RunEncryptedRestoreAsync(Path.Combine(_backupRoot, selected));
                return;
            }
            DialogResult dr = MessageBox.Show(
                "Restaurar o backup '" + selected + "' para " + _kiloGlobalDir + "?",
                "Confirmar Restauracao",
                MessageBoxButtons.YesNo,
                MessageBoxIcon.Question);
            if (dr != DialogResult.Yes) return;

            BeginOperation("Restaurando backup " + selected + "...", 3);
            int code = await RunPowerShellScriptAsync(Path.Combine(_tempDir, "scripts", "restore.ps1"), "\"" + selected + "\"", null, null);
            EndOperation(code == 0 ? "Restauracao concluida." : "Falha na restauracao.", code == 0 ? 100 : 0);
        }

        private void RefreshBackupList()
        {
            _lstBackups.Items.Clear();
            if (!Directory.Exists(_backupRoot))
            {
                _lblBackupCount.Text = "Nenhum backup encontrado em " + _backupRoot;
                return;
            }
            List<string> entries = new List<string>();
            foreach (string d in Directory.GetDirectories(_backupRoot))
            {
                entries.Add(Path.GetFileName(d));
            }
            foreach (string f in Directory.GetFiles(_backupRoot, "*.enc"))
            {
                entries.Add(Path.GetFileName(f));
            }
            entries.Sort(delegate(string a, string b) { return string.Compare(b, a, StringComparison.OrdinalIgnoreCase); });
            foreach (string e in entries) _lstBackups.Items.Add(e);
            _lblBackupCount.Text = entries.Count + " backup(s) encontrado(s) em " + _backupRoot;
        }

        private async Task RunDoctorAsync()
        {
            _doctorList.Items.Clear();
            int okCount = 0;
            int failCount = 0;
            int optCount = 0;
            string lastName = "";

            string args = _chkDoctorHandshake.Checked ? "" : "-SkipMcpHandshake";
            BeginOperation("Executando diagnostico real (doctor.ps1)...", 26);

            int code = await RunPowerShellScriptAsync(
                Path.Combine(_tempDir, "scripts", "doctor.ps1"),
                args,
                null,
                delegate(string line)
                {
                    string trimmed = line.Trim();
                    if (trimmed.StartsWith("[OK] "))
                    {
                        lastName = trimmed.Substring(5);
                        okCount++;
                        AddDoctorRow("OK", lastName, "", _okGreen);
                        BumpProgress("Doctor: " + lastName);
                    }
                    else if (trimmed.StartsWith("[FALHA] "))
                    {
                        lastName = trimmed.Substring(8);
                        failCount++;
                        AddDoctorRow("FALHA", lastName, "", _errRed);
                        BumpProgress("Doctor: " + lastName);
                    }
                    else if (trimmed.StartsWith("[OPCIONAL] "))
                    {
                        lastName = trimmed.Substring(11);
                        optCount++;
                        AddDoctorRow("OPCIONAL", lastName, "", _warnAmber);
                        BumpProgress("Doctor: " + lastName);
                    }
                    else if (!string.IsNullOrEmpty(trimmed) && (trimmed.StartsWith("Correcao:") || (!trimmed.StartsWith("===") && !trimmed.StartsWith("DIAGNOSTICO:") && !trimmed.StartsWith("Validando"))))
                    {
                        AppendDoctorDetail(trimmed);
                    }
                });

            _lblDoctorTotals.Text = okCount + " OK  •  " + failCount + " falhas  •  " + optCount + " opcionais";
            EndOperation("Diagnostico finalizado (exit " + code + ").", 100);
        }

        private void AppendDoctorDetail(string detail)
        {
            if (this.InvokeRequired)
            {
                this.Invoke(new Action<string>(AppendDoctorDetail), detail);
                return;
            }
            if (_doctorList.Items.Count == 0) return;
            ListViewItem last = _doctorList.Items[_doctorList.Items.Count - 1];
            string prev = last.SubItems[2].Text;
            last.SubItems[2].Text = string.IsNullOrEmpty(prev) ? detail : (prev + " | " + detail);
        }

        private void AddDoctorRow(string status, string name, string detail, Color color)
        {
            if (this.InvokeRequired)
            {
                this.Invoke(new Action<string, string, string, Color>(AddDoctorRow), status, name, detail, color);
                return;
            }
            ListViewItem item = new ListViewItem(status);
            item.SubItems.Add(name);
            item.SubItems.Add(detail);
            item.ForeColor = color;
            _doctorList.Items.Add(item);
        }

        private async Task RunCredsCommandAsync(string cmd)
        {
            _credList.Items.Clear();
            BeginOperation("Executando credentials.ps1 " + cmd + "...", 3);
            int code = await RunPowerShellScriptAsync(
                Path.Combine(_tempDir, "scripts", "credentials.ps1"),
                cmd,
                null,
                delegate(string line)
                {
                    string t = line.Trim();
                    if (t.Contains("="))
                    {
                        int idx = t.IndexOf('=');
                        AddCredRow(t.Substring(0, idx).Trim(), t.Substring(idx + 1).Trim(), _okGreen);
                    }
                    else if (t.StartsWith("[OK] "))
                    {
                        AddCredRow(t.Substring(5), "Configurada", _okGreen);
                    }
                    else if (t.StartsWith("[OPCIONAL] "))
                    {
                        AddCredRow(t.Substring(11), "Nao configurada", _warnAmber);
                    }
                });
            EndOperation("Credenciais (" + cmd + ") concluido.", code == 0 ? 100 : 0);
        }

        private void AddCredRow(string key, string status, Color color)
        {
            if (this.InvokeRequired)
            {
                this.Invoke(new Action<string, string, Color>(AddCredRow), key, status, color);
                return;
            }
            ListViewItem item = new ListViewItem(key);
            item.SubItems.Add(status);
            item.ForeColor = color;
            _credList.Items.Add(item);
        }

        private async Task RunEncryptedBackupAsync()
        {
            using (SaveFileDialog sfd = new SaveFileDialog())
            {
                sfd.Title = "Salvar Backup Criptografado (KENC2)";
                sfd.Filter = "Backup Criptografado (*.enc)|*.enc";
                if (!Directory.Exists(_backupRoot)) Directory.CreateDirectory(_backupRoot);
                sfd.InitialDirectory = _backupRoot;
                sfd.FileName = "credentials-" + DateTime.Now.ToString("yyyyMMdd-HHmmss") + ".enc";
                if (sfd.ShowDialog(this) != DialogResult.OK) return;

                using (PasswordDialog pd = new PasswordDialog("Backup Criptografado KENC2", "Defina a senha mestra (nao armazenada em disco):"))
                {
                    if (pd.ShowDialog(this) != DialogResult.OK || string.IsNullOrEmpty(pd.Password)) return;
                    BeginOperation("Gerando backup KENC2 autenticado...", 3);
                    int code = await RunPowerShellScriptAsync(
                        Path.Combine(_tempDir, "scripts", "credentials.ps1"),
                        "backup -Output \"" + sfd.FileName + "\"",
                        pd.Password,
                        null);
                    RefreshBackupList();
                    EndOperation(code == 0 ? "Backup .enc criado." : "Falha ao criar backup .enc.", code == 0 ? 100 : 0);
                }
            }
        }

        private async Task RunEncryptedRestoreAsync(string predefinedPath)
        {
            string inputPath = predefinedPath;
            if (string.IsNullOrEmpty(inputPath))
            {
                using (OpenFileDialog ofd = new OpenFileDialog())
                {
                    ofd.Title = "Selecionar Backup Criptografado (.enc)";
                    ofd.Filter = "Backup Criptografado (*.enc)|*.enc|Todos os arquivos (*.*)|*.*";
                    if (Directory.Exists(_backupRoot)) ofd.InitialDirectory = _backupRoot;
                    if (ofd.ShowDialog(this) != DialogResult.OK) return;
                    inputPath = ofd.FileName;
                }
            }

            using (PasswordDialog pd = new PasswordDialog("Restaurar Credenciais KENC2", "Digite a senha mestra para descriptografar e validar HMAC:"))
            {
                if (pd.ShowDialog(this) != DialogResult.OK || string.IsNullOrEmpty(pd.Password)) return;
                BeginOperation("Restaurando credenciais localmente...", 3);
                int code = await RunPowerShellScriptAsync(
                    Path.Combine(_tempDir, "scripts", "credentials.ps1"),
                    "restore -Input \"" + inputPath + "\"",
                    pd.Password,
                    null);
                EndOperation(code == 0 ? "Credenciais restauradas com seguranca." : "Falha na descriptografia (verifique a senha).", code == 0 ? 100 : 0);
            }
        }

        private async Task<int> RunPowerShellScriptAsync(string scriptPath, string args, string masterPassword, Action<string> onLine)
        {
            if (!File.Exists(scriptPath))
            {
                Log("[ERRO] Script nao encontrado: " + scriptPath);
                return 1;
            }

            return await Task.Run(delegate
            {
                try
                {
                    ProcessStartInfo psi = new ProcessStartInfo();
                    psi.FileName = "powershell.exe";
                    psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File \"" + scriptPath + "\"" + (string.IsNullOrEmpty(args) ? "" : " " + args);
                    psi.WorkingDirectory = Path.GetDirectoryName(scriptPath);
                    psi.UseShellExecute = false;
                    psi.RedirectStandardOutput = true;
                    psi.RedirectStandardError = true;
                    psi.CreateNoWindow = true;
                    psi.StandardOutputEncoding = Encoding.UTF8;
                    psi.StandardErrorEncoding = Encoding.UTF8;

                    if (!string.IsNullOrEmpty(masterPassword))
                    {
                        psi.EnvironmentVariables["KILO_MASTER_PASSWORD"] = masterPassword;
                    }

                    using (Process proc = Process.Start(psi))
                    {
                        _activeProcess = proc;
                        proc.OutputDataReceived += delegate(object s, DataReceivedEventArgs e)
                        {
                            if (!string.IsNullOrEmpty(e.Data))
                            {
                                Log(e.Data);
                                if (e.Data.IndexOf("[ETAPA]", StringComparison.Ordinal) >= 0 || e.Data.IndexOf("[OK]", StringComparison.Ordinal) >= 0)
                                {
                                    BumpProgress(e.Data.Trim());
                                }
                                if (onLine != null) onLine(e.Data);
                            }
                        };
                        proc.ErrorDataReceived += delegate(object s, DataReceivedEventArgs e)
                        {
                            if (!string.IsNullOrEmpty(e.Data))
                            {
                                Log("[ERRO] " + e.Data);
                            }
                        };

                        proc.BeginOutputReadLine();
                        proc.BeginErrorReadLine();
                        proc.WaitForExit();
                        _activeProcess = null;
                        return proc.ExitCode;
                    }
                }
                catch (Exception ex)
                {
                    _activeProcess = null;
                    Log("[EXCEPTION] " + ex.Message);
                    return 1;
                }
            });
        }

        private static bool ProbeCli(string command, string args, int timeoutMs, out string output)
        {
            output = "";
            try
            {
                ProcessStartInfo psi = new ProcessStartInfo("cmd.exe", "/c " + command + " " + args);
                psi.UseShellExecute = false;
                psi.RedirectStandardOutput = true;
                psi.RedirectStandardError = true;
                psi.CreateNoWindow = true;
                using (Process p = Process.Start(psi))
                {
                    string stdout = p.StandardOutput.ReadToEnd();
                    string stderr = p.StandardError.ReadToEnd();
                    if (!p.WaitForExit(timeoutMs))
                    {
                        try { p.Kill(); } catch { }
                        return false;
                    }
                    output = string.IsNullOrEmpty(stdout) ? stderr : stdout;
                    output = output.Trim();
                    int nl = output.IndexOfAny(new char[] { '\r', '\n' });
                    if (nl > 0 && args == "--version") output = output.Substring(0, nl).Trim();
                    return p.ExitCode == 0;
                }
            }
            catch
            {
                return false;
            }
        }

        private static int CountFilesSafe(string dir, string pattern)
        {
            try
            {
                if (!Directory.Exists(dir)) return 0;
                return Directory.GetFiles(dir, pattern).Length;
            }
            catch { return 0; }
        }

        private static int CountMcpsInJsonc(string path)
        {
            try
            {
                if (!File.Exists(path)) return 0;
                string txt = File.ReadAllText(path, Encoding.UTF8);
                Match m = Regex.Match(txt, "\"mcp\"\\s*:\\s*\\{([\\s\\S]*)\\}\\s*\\}\\s*$");
                if (!m.Success) return 0;
                MatchCollection matches = Regex.Matches(m.Groups[1].Value, "\"[a-zA-Z0-9_-]+\"\\s*:\\s*\\{\\s*\"type\"");
                return matches.Count;
            }
            catch { return 0; }
        }

        private static string RedactSensitive(string input)
        {
            if (string.IsNullOrEmpty(input)) return "";
            string s = Regex.Replace(input, "\\b(gho|ghp|ghu|ghs|ghr)_[A-Za-z0-9_]{10,}\\b", "[REDACTED_TOKEN]");
            s = Regex.Replace(s, "\\bfsh_[A-Za-z0-9_-]{10,}\\b", "[REDACTED_TOKEN]");
            s = Regex.Replace(s, "\\bsk-[A-Za-z0-9_-]{16,}\\b", "[REDACTED_KEY]");
            s = Regex.Replace(s, "\\bAIza[0-9A-Za-z_-]{20,}\\b", "[REDACTED_KEY]");
            return s;
        }

        private void Log(string message)
        {
            if (_logBox == null) return;
            if (_logBox.InvokeRequired)
            {
                _logBox.Invoke(new Action<string>(Log), message);
                return;
            }
            string safe = RedactSensitive(message);
            _logBox.AppendText("[" + DateTime.Now.ToString("HH:mm:ss") + "] " + safe + "\r\n");
            _logBox.SelectionStart = _logBox.TextLength;
            _logBox.ScrollToCaret();
        }
    }

    public class PasswordDialog : Form
    {
        public string Password { get; private set; }
        private readonly TextBox _txtPassword;

        public PasswordDialog(string title, string prompt)
        {
            this.Text = title;
            this.Size = new Size(420, 185);
            this.StartPosition = FormStartPosition.CenterParent;
            this.FormBorderStyle = FormBorderStyle.FixedDialog;
            this.MaximizeBox = false;
            this.MinimizeBox = false;
            this.Font = new Font("Segoe UI", 9F);

            Label lbl = new Label();
            lbl.Text = prompt;
            lbl.Location = new Point(20, 18);
            lbl.Size = new Size(370, 36);
            this.Controls.Add(lbl);

            _txtPassword = new TextBox();
            _txtPassword.Location = new Point(20, 58);
            _txtPassword.Size = new Size(364, 26);
            _txtPassword.UseSystemPasswordChar = true;
            this.Controls.Add(_txtPassword);

            Button btnOk = new Button();
            btnOk.Text = "Confirmar";
            btnOk.Location = new Point(214, 102);
            btnOk.Size = new Size(85, 30);
            btnOk.DialogResult = DialogResult.OK;
            btnOk.Click += delegate { Password = _txtPassword.Text; this.Close(); };
            this.Controls.Add(btnOk);

            Button btnCancel = new Button();
            btnCancel.Text = "Cancelar";
            btnCancel.Location = new Point(305, 102);
            btnCancel.Size = new Size(79, 30);
            btnCancel.DialogResult = DialogResult.Cancel;
            this.Controls.Add(btnCancel);

            this.AcceptButton = btnOk;
            this.CancelButton = btnCancel;
        }
    }
}