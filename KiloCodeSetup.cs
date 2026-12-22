using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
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
            
            bool isAdmin = new System.Security.Principal.WindowsPrincipal(
                System.Security.Principal.WindowsIdentity.GetCurrent())
                .IsInRole(System.Security.Principal.WindowsBuiltInRole.Administrator);
            
            try
            {
                string tempDir = ExtractResources();
                if (string.IsNullOrEmpty(tempDir))
                {
                    MessageBox.Show("Falha ao extrair recursos do instalador.", "Erro", MessageBoxButtons.OK, MessageBoxIcon.Error);
                    return 1;
                }
                
                Application.Run(new MainForm(tempDir, isAdmin));
                
                try { Directory.Delete(tempDir, true); } catch { }
                
                return 0;
            }
            catch (Exception ex)
            {
                MessageBox.Show("Erro fatal: " + ex.Message, "Erro", MessageBoxButtons.OK, MessageBoxIcon.Error);
                return 1;
            }
        }
        
        static string ExtractResources()
        {
            string tempDir = Path.Combine(Path.GetTempPath(), "KiloSetup-" + Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(tempDir);
            
            try
            {
                Assembly asm = Assembly.GetExecutingAssembly();
                using (Stream stream = asm.GetManifestResourceStream("config.zip"))
                {
                    if (stream == null)
                        throw new Exception("Recurso config.zip nao encontrado no executavel.");
                    
                    using (ZipArchive archive = new ZipArchive(stream, ZipArchiveMode.Read))
                    {
                        foreach (ZipArchiveEntry entry in archive.Entries)
                        {
                            string destPath = Path.GetFullPath(Path.Combine(tempDir, entry.FullName));
                            
                            if (!destPath.StartsWith(tempDir + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase) 
                                && destPath != tempDir)
                                throw new Exception("Caminho invalido no arquivo: " + entry.FullName);
                            
                            if (string.IsNullOrEmpty(entry.Name))
                            {
                                Directory.CreateDirectory(destPath);
                            }
                            else
                            {
                                Directory.CreateDirectory(Path.GetDirectoryName(destPath));
                                entry.ExtractToFile(destPath, true);
                            }
                        }
                    }
                }
                return tempDir;
            }
            catch
            {
                try { Directory.Delete(tempDir, true); } catch { }
                throw;
            }
        }
    }
    
    public class MainForm : Form
    {
        private string _tempDir;
        private bool _isAdmin;
        private TabControl _tabControl;
        private ProgressBar _progressBar;
        private Label _statusLabel;
        private TextBox _logBox;
        private Button _btnRun;
        private Button _btnCancel;
        private bool _isRunning = false;
        
        public MainForm(string tempDir, bool isAdmin)
        {
            _tempDir = tempDir;
            _isAdmin = isAdmin;
            InitializeUI();
        }
        
        private void InitializeUI()
        {
            this.Text = "Kilo Code Setup 2.0 - Instalador e Gerenciador";
            this.Size = new Size(900, 650);
            this.MinimumSize = new Size(800, 600);
            this.StartPosition = FormStartPosition.CenterScreen;
            this.Icon = SystemIcons.Shield;
            
            TableLayoutPanel mainLayout = new TableLayoutPanel();
            mainLayout.Dock = DockStyle.Fill;
            mainLayout.ColumnCount = 1;
            mainLayout.RowCount = 3;
            mainLayout.RowStyles.Add(new RowStyle(SizeType.Absolute, 60));
            mainLayout.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
            mainLayout.RowStyles.Add(new RowStyle(SizeType.Absolute, 120));
            this.Controls.Add(mainLayout);
            
            Panel header = new Panel();
            header.Dock = DockStyle.Fill;
            header.BackColor = Color.FromArgb(0, 51, 102);
            header.Padding = new Padding(20, 10, 20, 10);
            
            Label title = new Label();
            title.Text = "Kilo Code Setup 2.0";
            title.Font = new Font("Segoe UI", 18, FontStyle.Bold);
            title.ForeColor = Color.White;
            title.AutoSize = true;
            title.Location = new Point(20, 10);
            header.Controls.Add(title);
            
            Label subtitle = new Label();
            subtitle.Text = "Instalador portatil, autossuficiente e seguro para Windows 10/11";
            subtitle.Font = new Font("Segoe UI", 9);
            subtitle.ForeColor = Color.FromArgb(200, 220, 240);
            subtitle.AutoSize = true;
            subtitle.Location = new Point(20, 40);
            header.Controls.Add(subtitle);
            
            mainLayout.Controls.Add(header, 0, 0);
            
            _tabControl = new TabControl();
            _tabControl.Dock = DockStyle.Fill;
            _tabControl.Font = new Font("Segoe UI", 9);
            mainLayout.Controls.Add(_tabControl, 0, 1);
            
            CreateWelcomeTab();
            CreateInstallTab();
            CreateRepairTab();
            CreateBackupTab();
            CreateDiagnosticsTab();
            CreateCredentialsTab();
            
            Panel footer = new Panel();
            footer.Dock = DockStyle.Fill;
            footer.Padding = new Padding(20, 10, 20, 10);
            
            TableLayoutPanel footerLayout = new TableLayoutPanel();
            footerLayout.Dock = DockStyle.Fill;
            footerLayout.ColumnCount = 2;
            footerLayout.RowCount = 3;
            footerLayout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            footerLayout.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 150));
            footerLayout.RowStyles.Add(new RowStyle(SizeType.Absolute, 30));
            footerLayout.RowStyles.Add(new RowStyle(SizeType.Absolute, 30));
            footerLayout.RowStyles.Add(new RowStyle(SizeType.Absolute, 30));
            
            _statusLabel = new Label();
            _statusLabel.Text = "Pronto. Selecione uma aba e clique em Executar.";
            _statusLabel.Font = new Font("Segoe UI", 9);
            _statusLabel.Dock = DockStyle.Fill;
            footerLayout.Controls.Add(_statusLabel, 0, 0);
            
            _progressBar = new ProgressBar();
            _progressBar.Dock = DockStyle.Fill;
            _progressBar.Style = ProgressBarStyle.Continuous;
            footerLayout.Controls.Add(_progressBar, 0, 1);
            footerLayout.SetColumnSpan(_progressBar, 2);
            
            _logBox = new TextBox();
            _logBox.Multiline = true;
            _logBox.ReadOnly = true;
            _logBox.ScrollBars = ScrollBars.Vertical;
            _logBox.Font = new Font("Consolas", 8);
            _logBox.BackColor = Color.FromArgb(240, 240, 240);
            _logBox.Dock = DockStyle.Fill;
            footerLayout.Controls.Add(_logBox, 0, 2);
            footerLayout.SetColumnSpan(_logBox, 2);
            
            _btnRun = new Button();
            _btnRun.Text = "Executar";
            _btnRun.Dock = DockStyle.Fill;
            _btnRun.Font = new Font("Segoe UI", 10, FontStyle.Bold);
            _btnRun.BackColor = Color.FromArgb(0, 120, 215);
            _btnRun.ForeColor = Color.White;
            _btnRun.FlatStyle = FlatStyle.Flat;
            _btnRun.Click += BtnRun_Click;
            footerLayout.Controls.Add(_btnRun, 1, 0);
            footerLayout.SetRowSpan(_btnRun, 2);
            
            _btnCancel = new Button();
            _btnCancel.Text = "Cancelar";
            _btnCancel.Dock = DockStyle.Fill;
            _btnCancel.Font = new Font("Segoe UI", 9);
            _btnCancel.Enabled = false;
            _btnCancel.Click += (s, e) => { _isRunning = false; _btnCancel.Enabled = false; };
            footerLayout.Controls.Add(_btnCancel, 1, 2);
            
            footer.Controls.Add(footerLayout);
            mainLayout.Controls.Add(footer, 0, 2);
        }
        
        private void CreateWelcomeTab()
        {
            TabPage tab = new TabPage("Bem-vindo & Deteccao");
            tab.Padding = new Padding(20);
            
            RichTextBox rtb = new RichTextBox();
            rtb.Dock = DockStyle.Fill;
            rtb.ReadOnly = true;
            rtb.BorderStyle = BorderStyle.None;
            rtb.BackColor = this.BackColor;
            rtb.Font = new Font("Segoe UI", 10);
            rtb.Text = "Bem-vindo ao Kilo Code Setup 2.0!\n\n" +
                "Este instalador configura completamente seu ambiente de desenvolvimento Kilo Code no Windows 10/11 x64.\n\n" +
                "FUNCIONALIDADES:\n" +
                "  - Instalacao automatica de dependencias (VS Code, Git, Node.js, GitHub CLI, Wrangler)\n" +
                "  - Configuracao completa do Kilo Code (modelos, permissoes, 10 MCPs, 20 agentes, 6 comandos)\n" +
                "  - Restauracao segura de credenciais com criptografia AES-256\n" +
                "  - Backup e restauracao de configuracoes\n" +
                "  - Diagnostico completo do ambiente\n" +
                "  - Reparacao e atualizacao de instalacoes existentes\n" +
                "  - Interface grafica profissional em portugues\n" +
                "  - Execucao por duplo clique - sem comandos manuais\n\n" +
                "DETECCAO DO AMBIENTE ATUAL:\n" + RunDetection();
            
            tab.Controls.Add(rtb);
            _tabControl.TabPages.Add(tab);
        }
        
        private string RunDetection()
        {
            StringBuilder sb = new StringBuilder();
            
            bool hasCode = File.Exists(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Programs", "Microsoft VS Code", "Code.exe")) ||
                          File.Exists(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "Microsoft VS Code", "Code.exe")) ||
                          File.Exists(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86), "Microsoft VS Code", "Code.exe"));
            
            string kiloDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".config", "kilo");
            bool hasKiloConfig = Directory.Exists(kiloDir);
            int agentCount = 0, commandCount = 0;
            if (hasKiloConfig)
            {
                try { agentCount = Directory.GetFiles(Path.Combine(kiloDir, "agent"), "*.md").Length; } catch { }
                try { commandCount = Directory.GetFiles(Path.Combine(kiloDir, "command"), "*.md").Length; } catch { }
            }
            
            string[] tools = { "node", "npm", "git", "gh", "npx", "wrangler", "code" };
            foreach (string tool in tools)
            {
                bool found = false;
                try
                {
                    Process p = Process.Start(new ProcessStartInfo(tool, "--version") { UseShellExecute = false, RedirectStandardOutput = true, CreateNoWindow = true });
                    p.WaitForExit(2000);
                    found = p.ExitCode == 0;
                }
                catch { }
                sb.AppendLine("  " + (found ? "[OK]" : "[FALHA]") + " " + tool + ": " + (found ? "Instalado" : "Nao encontrado"));
            }
            
            sb.AppendLine("\n  " + (hasCode ? "[OK]" : "[FALHA]") + " VS Code: " + (hasCode ? "Instalado" : "Nao instalado"));
            sb.AppendLine("  " + (hasKiloConfig ? "[OK]" : "[FALHA]") + " Kilo Config: " + (hasKiloConfig ? "Encontrado (" + agentCount + " agentes, " + commandCount + " comandos)" : "Nao configurado"));
            
            bool ghAuth = false;
            try
            {
                Process p = Process.Start(new ProcessStartInfo("gh", "auth status") { UseShellExecute = false, RedirectStandardOutput = true, CreateNoWindow = true });
                p.WaitForExit(3000);
                string output = p.StandardOutput.ReadToEnd();
                ghAuth = output.Contains("Logged in");
            }
            catch { }
            sb.AppendLine("  " + (ghAuth ? "[OK]" : "[FALHA]") + " GitHub CLI: " + (ghAuth ? "Autenticado" : "Nao autenticado"));
            
            sb.AppendLine("\n  [INFO] Executando como: " + (_isAdmin ? "Administrador" : "Usuario padrao"));
            sb.AppendLine("  [INFO] Usuario: " + Environment.UserName + " @ " + Environment.MachineName);
            sb.AppendLine("  [INFO] Windows: " + Environment.OSVersion.Version.ToString());
            
            return sb.ToString();
        }
        
        private void CreateInstallTab()
        {
            TabPage tab = new TabPage("Instalacao Completa");
            tab.Padding = new Padding(20);
            
            RichTextBox rtb = new RichTextBox();
            rtb.Dock = DockStyle.Fill;
            rtb.ReadOnly = true;
            rtb.BorderStyle = BorderStyle.None;
            rtb.BackColor = this.BackColor;
            rtb.Font = new Font("Segoe UI", 10);
            rtb.Text = "INSTALACAO COMPLETA DO KILO CODE\n\n" +
                "Esta opcao executa a instalacao completa do zero:\n\n" +
                "ETAPAS:\n" +
                "1. Verificacao de pre-requisitos (PowerShell 5.1+, Windows 10/11 x64)\n" +
                "2. Instalacao de dependencias via winget/npm:\n" +
                "   - Visual Studio Code\n" +
                "   - Git\n" +
                "   - Node.js LTS (inclui npm, npx)\n" +
                "   - GitHub CLI\n" +
                "   - Wrangler\n" +
                "3. Instalacao da extensao kilocode.kilo-code no VS Code\n" +
                "4. Configuracao do settings.json do VS Code para Kilo Code\n" +
                "5. Copia de todas as configuracoes globais:\n" +
                "   - kilo.jsonc (modelos, permissoes, 10 MCPs)\n" +
                "   - model-selection.jsonc (selecao inteligente de modelos)\n" +
                "   - GLOBAL_EXECUTION_PROTOCOL.md\n" +
                "   - 20 agentes especializados\n" +
                "   - 6 comandos globais\n" +
                "6. Criacao do perfil PowerShell com KILO_GLOBAL_CONFIG\n" +
                "7. Criacao de template .env.example para credenciais\n" +
                "8. Validacao final com doctor.ps1\n\n" +
                "REQUISITOS:\n" +
                "- Conexao com internet (para downloads)\n" +
                "- Permissao de administrador (para winget)\n" +
                "- ~2GB de espaco em disco\n\n" +
                "CLIQUE EM 'EXECUTAR' PARA INICIAR A INSTALACAO COMPLETA.";
            tab.Controls.Add(rtb);
            _tabControl.TabPages.Add(tab);
        }
        
        private void CreateRepairTab()
        {
            TabPage tab = new TabPage("Reparacao & Atualizacao");
            tab.Padding = new Padding(20);
            
            RichTextBox rtb = new RichTextBox();
            rtb.Dock = DockStyle.Fill;
            rtb.ReadOnly = true;
            rtb.BorderStyle = BorderStyle.None;
            rtb.BackColor = this.BackColor;
            rtb.Font = new Font("Segoe UI", 10);
            rtb.Text = "REPARACAO E ATUALIZACAO\n\n" +
                "REPARAR INSTALACAO EXISTENTE:\n" +
                "- Verifica integridade de todos os componentes\n" +
                "- Reinstala dependencias faltantes\n" +
                "- Restaura configuracoes corrompidas ou ausentes\n" +
                "- Repara agentes/comandos danificados\n" +
                "- Reinstala extensao Kilo Code se necessario\n" +
                "- Nao remove credenciais validas\n\n" +
                "ATUALIZAR CONFIGURACOES:\n" +
                "- Sincroniza configuracoes do repositorio para a maquina\n" +
                "- Atualiza kilo.jsonc, model-selection.jsonc, protocolo\n" +
                "- Atualiza todos os 20 agentes e 6 comandos\n" +
                "- Preserva personalizacoes locais (faz backup antes)\n" +
                "- Valida integridade apos atualizacao\n\n" +
                "OPCOES AVANCADAS:\n" +
                "- Sincronizacao bidirecional (repositorio <-> maquina)\n" +
                "- Reparacao seletiva de componentes especificos\n" +
                "- Rollback automatico em caso de falha\n\n" +
                "CLIQUE EM 'EXECUTAR' PARA INICIAR REPARACAO/ATUALIZACAO.";
            tab.Controls.Add(rtb);
            _tabControl.TabPages.Add(tab);
        }
        
        private void CreateBackupTab()
        {
            TabPage tab = new TabPage("Backup & Restauracao");
            tab.Padding = new Padding(20);
            
            RichTextBox rtb = new RichTextBox();
            rtb.Dock = DockStyle.Fill;
            rtb.ReadOnly = true;
            rtb.BorderStyle = BorderStyle.None;
            rtb.BackColor = this.BackColor;
            rtb.Font = new Font("Segoe UI", 10);
            rtb.Text = "BACKUP E RESTAURACAO SEGURA\n\n" +
                "BACKUP DE CONFIGURACOES:\n" +
                "- Cria backup timestampado em ~/.config/kilo/backups/\n" +
                "- Inclui: kilo.jsonc, model-selection.jsonc, protocolo, agentes, comandos\n" +
                "- Opcionalmente inclui .env.local (credenciais - marcar como sensivel)\n" +
                "- Gera manifesto JSON com metadados do backup\n" +
                "- Nao inclui segredos em texto puro nos logs\n\n" +
                "BACKUP CRIPTOGRAFADO DE CREDENCIAIS (NOVO):\n" +
                "- Criptografia AES-256 com PBKDF2 (100.000 iteracoes)\n" +
                "- Senha mestra definida pelo usuario\n" +
                "- Inclui: variaveis de ambiente, .env.local, token GitHub CLI\n" +
                "- Arquivo .enc portavel entre maquinas Windows\n" +
                "- Nao depende de DPAPI (portavel apos formatacao)\n\n" +
                "RESTAURACAO:\n" +
                "- Restaura backup de configuracoes (idempotente)\n" +
                "- Restaura credenciais criptografadas (requer senha mestra)\n" +
                "- Valida integridade apos restauracao\n" +
                "- Lista backups disponiveis com datas\n\n" +
                "CLIQUE EM 'EXECUTAR' PARA ABRIR MENU DE BACKUP/RESTAURACAO.";
            tab.Controls.Add(rtb);
            _tabControl.TabPages.Add(tab);
        }
        
        private void CreateDiagnosticsTab()
        {
            TabPage tab = new TabPage("Diagnostico Completo");
            tab.Padding = new Padding(20);
            
            RichTextBox rtb = new RichTextBox();
            rtb.Dock = DockStyle.Fill;
            rtb.ReadOnly = true;
            rtb.BorderStyle = BorderStyle.None;
            rtb.BackColor = this.BackColor;
            rtb.Font = new Font("Segoe UI", 10);
            rtb.Text = "DIAGNOSTICO COMPLETO DO AMBIENTE (doctor.ps1)\n\n" +
                "VERIFICA:\n" +
                "[OK] Diretorio global Kilo (~/.config/kilo)\n" +
                "[OK] kilo.jsonc (sintaxe, modelo, permissoes, MCPs)\n" +
                "[OK] model-selection.jsonc\n" +
                "[OK] 20 agentes especializados\n" +
                "[OK] 6 comandos globais\n" +
                "[OK] GLOBAL_EXECUTION_PROTOCOL.md\n" +
                "[OK] Ferramentas CLI: node, npm, git, gh, npx, wrangler, code\n" +
                "[OK] Extensao Kilo Code no VS Code\n" +
                "[OK] 10 servidores MCP via npx (com timeout de 30s)\n" +
                "[OK] Variaveis de ambiente para MCPs autenticados\n" +
                "[OK] Autenticacao GitHub CLI\n\n" +
                "TESTE REAL DE MCPs:\n" +
                "- Cada MCP testado com --help ou comando apropriado\n" +
                "- Timeout de 30 segundos por MCP\n" +
                "- Identifica pacotes que requerem configuracao adicional\n" +
                "- Nao considera 'pacote disponivel' como 'MCP operacional'\n\n" +
                "RELATORIO FINAL:\n" +
                "- Status individual de cada componente\n" +
                "- Lista de problemas encontrados com correcoes sugeridas\n" +
                "- Codigo de saida: 0 = tudo OK, >0 = numero de problemas\n\n" +
                "CLIQUE EM 'EXECUTAR' PARA RODAR DIAGNOSTICO COMPLETO.";
            tab.Controls.Add(rtb);
            _tabControl.TabPages.Add(tab);
        }
        
        private void CreateCredentialsTab()
        {
            TabPage tab = new TabPage("Gerenciador de Credenciais");
            tab.Padding = new Padding(20);
            
            RichTextBox rtb = new RichTextBox();
            rtb.Dock = DockStyle.Fill;
            rtb.ReadOnly = true;
            rtb.BorderStyle = BorderStyle.None;
            rtb.BackColor = this.BackColor;
            rtb.Font = new Font("Segoe UI", 10);
            rtb.Text = "GERENCIADOR SEGURO DE CREDENCIAIS (credentials.ps1)\n\n" +
                "FUNCIONALIDADES:\n" +
                "- Backup criptografado (AES-256 + PBKDF2)\n" +
                "- Restauracao segura com senha mestra\n" +
                "- Listagem de credenciais detectadas (valores mascarados)\n" +
                "- Validacao de credenciais configuradas\n\n" +
                "CREDENCIAIS GERENCIADAS:\n" +
                "- GITHUB_TOKEN / GitHub CLI token\n" +
                "- POSTGRES_CONNECTION_STRING\n" +
                "- BRAVE_API_KEY\n" +
                "- GDRIVE_CREDENTIALS\n" +
                "- OPENAI_API_KEY, ANTHROPIC_API_KEY, OPENROUTER_API_KEY\n" +
                "- AZURE_OPENAI_API_KEY, GOOGLE_API_KEY\n" +
                "- AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY\n" +
                "- DOCKER_HUB_TOKEN\n" +
                "- CLOUDFLARE_API_TOKEN, VERCEL_TOKEN, SUPABASE_ACCESS_TOKEN\n" +
                "- Arquivo .env.local completo\n\n" +
                "SEGURANCA:\n" +
                "- Senha mestra nunca armazenada\n" +
                "- Criptografia autenticada (confidencialidade + integridade)\n" +
                "- Salt aleatorio por backup\n" +
                "- IV aleatorio por criptografia\n" +
                "- 100.000 iteracoes PBKDF2-SHA256\n" +
                "- Arquivo .enc portavel (nao usa DPAPI)\n\n" +
                "EDICAO PERSONAL DO EXECUTAVEL:\n" +
                "- Voce pode gerar uma versao pessoal com backup.enc embutido\n" +
                "- A versao generica no GitHub Releases NAO contem credenciais\n" +
                "- Use: .\\credentials.ps1 backup -Password 'sua_senha' -Output backup.enc\n" +
                "- Em seguida, recompile o instalador com o backup.enc incluido\n\n" +
                "CLIQUE EM 'EXECUTAR' PARA ABRIR MENU DE CREDENCIAIS.";
            tab.Controls.Add(rtb);
            _tabControl.TabPages.Add(tab);
        }
        
        private async void BtnRun_Click(object sender, EventArgs e)
        {
            if (_isRunning) return;
            
            _isRunning = true;
            _btnRun.Enabled = false;
            _btnCancel.Enabled = true;
            _progressBar.Value = 0;
            _progressBar.Style = ProgressBarStyle.Marquee;
            _logBox.Clear();
            
            int tabIndex = _tabControl.SelectedIndex;
            
            try
            {
                switch (tabIndex)
                {
                    case 0: await RunDetectionAsync(); break;
                    case 1: await RunFullInstallAsync(); break;
                    case 2: await RunRepairAsync(); break;
                    case 3: await RunBackupMenuAsync(); break;
                    case 4: await RunDiagnosticsAsync(); break;
                    case 5: await RunCredentialsMenuAsync(); break;
                }
            }
            catch (Exception ex)
            {
                Log("[ERRO] " + ex.Message);
                MessageBox.Show("Erro: " + ex.Message, "Erro", MessageBoxButtons.OK, MessageBoxIcon.Error);
            }
            finally
            {
                _isRunning = false;
                _btnRun.Enabled = true;
                _btnCancel.Enabled = false;
                _progressBar.Style = ProgressBarStyle.Continuous;
                _progressBar.Value = 100;
                _statusLabel.Text = "Concluido.";
            }
        }
        
        private async Task RunDetectionAsync()
        {
            Log("Executando deteccao de ambiente...");
            _statusLabel.Text = "Detectando ambiente...";
            
            string detection = RunDetection();
            Log(detection);
            
            _statusLabel.Text = "Deteccao concluida.";
            Log("\nDeteccao finalizada. Veja os resultados acima.");
        }
        
        private async Task RunFullInstallAsync()
        {
            Log("Iniciando instalacao completa...");
            _statusLabel.Text = "Instalacao completa - Executando install.ps1...";
            
            string scriptPath = Path.Combine(_tempDir, "scripts", "install.ps1");
            if (!File.Exists(scriptPath))
            {
                throw new FileNotFoundException("Script install.ps1 nao encontrado em " + scriptPath);
            }
            
            await RunPowerShellScript(scriptPath, "-ExecutionPolicy Bypass");
            
            Log("\nInstalacao completa finalizada!");
            _statusLabel.Text = "Instalacao concluida. Reinicie o VS Code.";
        }
        
        private async Task RunRepairAsync()
        {
            Log("Iniciando reparacao/atualizacao...");
            _statusLabel.Text = "Reparacao - Executando update.ps1...";
            
            string scriptPath = Path.Combine(_tempDir, "scripts", "update.ps1");
            if (!File.Exists(scriptPath))
            {
                throw new FileNotFoundException("Script update.ps1 nao encontrado");
            }
            
            await RunPowerShellScript(scriptPath, "-ExecutionPolicy Bypass");
            
            _statusLabel.Text = "Validando reparacao com doctor.ps1...";
            string doctorPath = Path.Combine(_tempDir, "scripts", "doctor.ps1");
            if (File.Exists(doctorPath))
            {
                await RunPowerShellScript(doctorPath, "-ExecutionPolicy Bypass");
            }
            
            Log("\nReparacao/Atualizacao finalizada!");
            _statusLabel.Text = "Reparacao concluida.";
        }
        
        private async Task RunBackupMenuAsync()
        {
            var menu = new ContextMenuStrip();
            menu.Items.Add("Criar Backup de Configuracoes", null, (s, e) => { _ = RunBackupAsync(false); });
            menu.Items.Add("Criar Backup Criptografado de Credenciais", null, (s, e) => { _ = RunBackupAsync(true); });
            menu.Items.Add("Restaurar Backup de Configuracoes", null, (s, e) => { RunRestoreAsync(false); });
            menu.Items.Add("Restaurar Backup Criptografado de Credenciais", null, (s, e) => { RunRestoreAsync(true); });
            menu.Items.Add("Listar Backups Disponiveis", null, (s, e) => { ListBackups(); });
            
            menu.Show(_btnRun, new Point(0, -menu.Height));
            
            await Task.CompletedTask;
        }
        
        private async Task RunBackupAsync(bool credentials)
        {
            string scriptPath = Path.Combine(_tempDir, "scripts", credentials ? "credentials.ps1" : "backup.ps1");
            if (!File.Exists(scriptPath))
            {
                Log("[ERRO] Script nao encontrado: " + scriptPath);
                return;
            }
            
            if (credentials)
            {
                using (var dialog = new PasswordDialog("Backup Criptografado de Credenciais", "Digite a senha mestra para criptografar:"))
                {
                    if (dialog.ShowDialog(this) == DialogResult.OK)
                    {
                        string password = dialog.Password;
                        string backupDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".config", "kilo", "backups");
                        Directory.CreateDirectory(backupDir);
                        string outputPath = Path.Combine(backupDir, "credentials-" + DateTime.Now.ToString("yyyyMMdd-HHmmss") + ".enc");
                        
                        _statusLabel.Text = "Criando backup criptografado...";
                        Log("Executando: credentials.ps1 backup -Password ******** -Output " + outputPath);
                        
                        await RunPowerShellScript(scriptPath, "-ExecutionPolicy Bypass backup -Password \"" + password + "\" -Output \"" + outputPath + "\"");
                    }
                }
            }
            else
            {
                _statusLabel.Text = "Criando backup de configuracoes...";
                Log("Executando: backup.ps1");
                await RunPowerShellScript(scriptPath, "-ExecutionPolicy Bypass");
            }
        }
        
        private void RunRestoreAsync(bool credentials)
        {
            string backupRoot = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".config", "kilo", "backups");
            if (!Directory.Exists(backupRoot))
            {
                MessageBox.Show("Nenhum backup encontrado.", "Info", MessageBoxButtons.OK, MessageBoxIcon.Information);
                return;
            }
            
            var files = Directory.GetFiles(backupRoot, credentials ? "*.enc" : "backup-*", SearchOption.AllDirectories);
            if (files.Length == 0)
            {
                MessageBox.Show("Nenhum backup do tipo " + (credentials ? "credenciais (.enc)" : "configuracoes") + " encontrado.", "Info", MessageBoxButtons.OK, MessageBoxIcon.Information);
                return;
            }
            
            using (var dialog = new RestoreDialog(files, credentials))
            {
                if (dialog.ShowDialog(this) == DialogResult.OK)
                {
                    string selectedFile = dialog.SelectedFile;
                    string scriptPath = Path.Combine(_tempDir, "scripts", credentials ? "credentials.ps1" : "restore.ps1");
                    
                    if (credentials)
                    {
                        using (var pwdDialog = new PasswordDialog("Restaurar Credenciais", "Digite a senha mestra para descriptografar:"))
                        {
                            if (pwdDialog.ShowDialog(this) == DialogResult.OK)
                            {
                                _ = RunPowerShellScript(scriptPath, "-ExecutionPolicy Bypass restore -Password \"" + pwdDialog.Password + "\" -Input \"" + selectedFile + "\"");
                            }
                        }
                    }
                    else
                    {
                        string backupName = Path.GetFileName(selectedFile);
                        if (backupName.StartsWith("backup-"))
                            backupName = backupName.Substring(7);
                        if (backupName.EndsWith(".enc"))
                            backupName = backupName.Substring(0, backupName.Length - 4);
                        
                        _ = RunPowerShellScript(scriptPath, "-ExecutionPolicy Bypass \"" + backupName + "\"");
                    }
                }
            }
        }
        
        private void ListBackups()
        {
            string backupRoot = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".config", "kilo", "backups");
            if (!Directory.Exists(backupRoot))
            {
                Log("Nenhum diretorio de backup encontrado.");
                return;
            }
            
            var dirs = Directory.GetDirectories(backupRoot, "backup-*");
            var files = Directory.GetFiles(backupRoot, "*.enc");
            
            Log("=== BACKUPS DE CONFIGURACOES ===");
            Array.Sort(dirs, (a, b) => string.Compare(b, a, StringComparison.Ordinal));
            foreach (var d in dirs)
            {
                Log("  " + Path.GetFileName(d));
            }
            
            Log("\n=== BACKUPS CRIPTOGRAFADOS DE CREDENCIAIS ===");
            Array.Sort(files, (a, b) => string.Compare(b, a, StringComparison.Ordinal));
            foreach (var f in files)
            {
                Log("  " + Path.GetFileName(f));
            }
        }
        
        private async Task RunDiagnosticsAsync()
        {
            Log("Executando diagnostico completo (doctor.ps1)...");
            _statusLabel.Text = "Diagnostico - Executando doctor.ps1...";
            
            string scriptPath = Path.Combine(_tempDir, "scripts", "doctor.ps1");
            if (!File.Exists(scriptPath))
            {
                throw new FileNotFoundException("Script doctor.ps1 nao encontrado");
            }
            
            await RunPowerShellScript(scriptPath, "-ExecutionPolicy Bypass");
            
            Log("\nDiagnostico finalizado!");
            _statusLabel.Text = "Diagnostico concluido.";
        }
        
        private async Task RunCredentialsMenuAsync()
        {
            var menu = new ContextMenuStrip();
            menu.Items.Add("Listar Credenciais Detectadas", null, (s, e) => { _ = RunCredsCommand("list"); });
            menu.Items.Add("Validar Credenciais", null, (s, e) => { _ = RunCredsCommand("validate"); });
            menu.Items.Add("Criar Backup Criptografado", null, (s, e) => { _ = RunBackupAsync(true); });
            menu.Items.Add("Restaurar Backup Criptografado", null, (s, e) => { RunRestoreAsync(true); });
            
            menu.Show(_btnRun, new Point(0, -menu.Height));
            await Task.CompletedTask;
        }
        
        private async Task RunCredsCommand(string cmd)
        {
            string scriptPath = Path.Combine(_tempDir, "scripts", "credentials.ps1");
            if (!File.Exists(scriptPath))
            {
                Log("[ERRO] Script nao encontrado: " + scriptPath);
                return;
            }
            
            _statusLabel.Text = "Credenciais - Executando " + cmd + "...";
            Log("Executando: credentials.ps1 " + cmd);
            await RunPowerShellScript(scriptPath, "-ExecutionPolicy Bypass " + cmd);
        }
        
        private async Task RunPowerShellScript(string scriptPath, string args)
        {
            await Task.Run(() =>
            {
                try
                {
                    ProcessStartInfo psi = new ProcessStartInfo
                    {
                        FileName = "powershell.exe",
                        Arguments = "-NoProfile -ExecutionPolicy Bypass -File \"" + scriptPath + "\" " + args,
                        WorkingDirectory = Path.GetDirectoryName(scriptPath),
                        UseShellExecute = false,
                        RedirectStandardOutput = true,
                        RedirectStandardError = true,
                        CreateNoWindow = true,
                        StandardOutputEncoding = Encoding.UTF8,
                        StandardErrorEncoding = Encoding.UTF8
                    };
                    
                    using (Process proc = Process.Start(psi))
                    {
                        proc.OutputDataReceived += (s, e) => {
                            if (!string.IsNullOrEmpty(e.Data))
                                this.Invoke(new Action(() => Log(e.Data)));
                        };
                        proc.ErrorDataReceived += (s, e) => {
                            if (!string.IsNullOrEmpty(e.Data))
                                this.Invoke(new Action(() => Log("[ERRO] " + e.Data)));
                        };
                        
                        proc.BeginOutputReadLine();
                        proc.BeginErrorReadLine();
                        proc.WaitForExit();
                        
                        this.Invoke(new Action(() => {
                            if (proc.ExitCode != 0)
                                Log("[EXIT CODE] " + proc.ExitCode.ToString());
                        }));
                    }
                }
                catch (Exception ex)
                {
                    this.Invoke(new Action(() => Log("[EXCEPTION] " + ex.Message)));
                }
            });
        }
        
        private void Log(string message)
        {
            if (_logBox.InvokeRequired)
            {
                _logBox.Invoke(new Action(() => Log(message)));
                return;
            }
            
            _logBox.AppendText("[" + DateTime.Now.ToString("HH:mm:ss") + "] " + message + "\r\n");
            _logBox.ScrollToCaret();
        }
    }
    
    public class PasswordDialog : Form
    {
        public string Password { get; private set; }
        private TextBox _txtPassword;
        
        public PasswordDialog(string title, string prompt)
        {
            this.Text = title;
            this.Size = new Size(400, 180);
            this.StartPosition = FormStartPosition.CenterParent;
            this.FormBorderStyle = FormBorderStyle.FixedDialog;
            this.MaximizeBox = false;
            this.MinimizeBox = false;
            
            Label lbl = new Label();
            lbl.Text = prompt;
            lbl.Location = new Point(20, 20);
            lbl.Size = new Size(350, 40);
            lbl.Font = new Font("Segoe UI", 9);
            this.Controls.Add(lbl);
            
            _txtPassword = new TextBox();
            _txtPassword.Location = new Point(20, 60);
            _txtPassword.Size = new Size(350, 25);
            _txtPassword.PasswordChar = '\u25CF';
            _txtPassword.Font = new Font("Segoe UI", 10);
            this.Controls.Add(_txtPassword);
            
            Button btnOk = new Button();
            btnOk.Text = "OK";
            btnOk.Location = new Point(200, 100);
            btnOk.Size = new Size(75, 30);
            btnOk.DialogResult = DialogResult.OK;
            btnOk.Click += (s, e) => { Password = _txtPassword.Text; this.Close(); };
            this.Controls.Add(btnOk);
            
            Button btnCancel = new Button();
            btnCancel.Text = "Cancelar";
            btnCancel.Location = new Point(285, 100);
            btnCancel.Size = new Size(75, 30);
            btnCancel.DialogResult = DialogResult.Cancel;
            this.Controls.Add(btnCancel);
            
            this.AcceptButton = btnOk;
            this.CancelButton = btnCancel;
        }
    }
    
    public class RestoreDialog : Form
    {
        public string SelectedFile { get; private set; }
        private ListBox _listBox;
        private string[] _files;
        
        public RestoreDialog(string[] files, bool credentials)
        {
            _files = files;
            this.Text = credentials ? "Selecionar Backup de Credenciais" : "Selecionar Backup de Configuracoes";
            this.Size = new Size(500, 400);
            this.StartPosition = FormStartPosition.CenterParent;
            this.FormBorderStyle = FormBorderStyle.FixedDialog;
            this.MaximizeBox = false;
            this.MinimizeBox = false;
            
            Label lbl = new Label();
            lbl.Text = "Selecione o backup para restaurar:";
            lbl.Location = new Point(20, 20);
            lbl.Size = new Size(450, 20);
            lbl.Font = new Font("Segoe UI", 9);
            this.Controls.Add(lbl);
            
            _listBox = new ListBox();
            _listBox.Location = new Point(20, 50);
            _listBox.Size = new Size(450, 250);
            _listBox.Font = new Font("Consolas", 9);
            Array.Sort(files, (a, b) => string.Compare(Path.GetFileName(b), Path.GetFileName(a), StringComparison.Ordinal));
            foreach (string f in files)
            {
                _listBox.Items.Add(Path.GetFileName(f));
            }
            if (_listBox.Items.Count > 0)
                _listBox.SelectedIndex = 0;
            this.Controls.Add(_listBox);
            
            Button btnOk = new Button();
            btnOk.Text = "Restaurar";
            btnOk.Location = new Point(310, 315);
            btnOk.Size = new Size(75, 30);
            btnOk.DialogResult = DialogResult.OK;
            btnOk.Click += (s, e) => {
                if (_listBox.SelectedItem != null)
                {
                    string fileName = _listBox.SelectedItem.ToString();
                    foreach (string f in _files)
                    {
                        if (Path.GetFileName(f) == fileName)
                        {
                            SelectedFile = f;
                            break;
                        }
                    }
                }
                this.Close();
            };
            this.Controls.Add(btnOk);
            
            Button btnCancel = new Button();
            btnCancel.Text = "Cancelar";
            btnCancel.Location = new Point(395, 315);
            btnCancel.Size = new Size(75, 30);
            btnCancel.DialogResult = DialogResult.Cancel;
            this.Controls.Add(btnCancel);
            
            this.AcceptButton = btnOk;
            this.CancelButton = btnCancel;
        }
    }
}