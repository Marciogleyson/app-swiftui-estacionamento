//
//  EstacionamentoAppApp.swift
//  EstacionamentoApp
//
//  Created by Marcio Ramos on 15/10/25.
//

import SwiftUI
import Combine
import CryptoKit

// MARK: - App Entry Point
@main
struct EstacionamentoApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

// MARK: - Models

struct User: Codable, Identifiable {
    let id: String
    var nome: String
    var email: String
    var telefone: String
    var tipo: TipoUsuario
    var veiculosCadastrados: [String]
    
    enum TipoUsuario: String, Codable {
        case mensalista = "mensalista"
        case diarista = "diarista"
    }
}

struct Veiculo: Codable, Identifiable {
    let id: String
    var placa: String
    var tipo: TipoVeiculo
    var modelo: String?
    var cor: String?
    var proprietario: String?
    
    enum TipoVeiculo: String, Codable, CaseIterable {
        case carro = "Carro"
        case moto = "Moto"
    }
}

struct Estacionamento: Codable, Identifiable {
    let id: String
    var veiculo: Veiculo
    var vaga: String
    var entrada: Date
    var saida: Date?
    var valorTotal: Double?
    var metodoPagamento: MetodoPagamento?
    var pago: Bool
    
    enum MetodoPagamento: String, Codable, CaseIterable {
        case pix = "PIX"
        case credito = "Crédito"
        case debito = "Débito"
        case dinheiro = "Dinheiro"
    }
    
    var tempoEstacionado: TimeInterval {
        let fim = saida ?? Date()
        return fim.timeIntervalSince(entrada)
    }
    
    var tempoFormatado: String {
        let tempo = Int(tempoEstacionado)
        let horas = tempo / 3600
        let minutos = (tempo % 3600) / 60
        return String(format: "%02d:%02d", horas, minutos)
    }
}

struct Estatisticas: Codable {
    var totalVeiculos: Int
    var carrosAtivos: Int
    var motosAtivas: Int
    var receitaTotal: Double
    var receitaHoje: Double
    var vagasDisponiveis: Int
    var vagasOcupadas: Int
}

// MARK: - Errors

enum EstacionamentoError: LocalizedError {
    case vagaIndisponivel
    case placaInvalida
    case veiculoDuplicado
    case limiteExcedido
    case dadosInvalidos
    
    var errorDescription: String? {
        switch self {
        case .vagaIndisponivel: return "Não há vagas disponíveis"
        case .placaInvalida: return "Placa em formato inválido"
        case .veiculoDuplicado: return "Veículo já está estacionado"
        case .limiteExcedido: return "Limite de veículos atingido"
        case .dadosInvalidos: return "Dados inválidos"
        }
    }
}

// MARK: - Utilities

struct CalculadoraEstacionamento {
    static func calcularValor(tipo: Veiculo.TipoVeiculo, tempo: TimeInterval) -> Double {
        let horas = tempo / 3600
        let taxa = tipo == .carro ? 5.0 : 3.0
        return max(horas * taxa, taxa)
    }
    
    static func calcularTaxaOcupacao(ocupadas: Int, total: Int) -> Double {
        guard total > 0 else { return 0 }
        return Double(ocupadas) / Double(total) * 100
    }
}

struct Validador {
    static func validarEmail(_ email: String) -> Bool {
        let emailRegex = "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,64}"
        let predicate = NSPredicate(format: "SELF MATCHES %@", emailRegex)
        return predicate.evaluate(with: email)
    }
    
    static func validarTelefone(_ telefone: String) -> Bool {
        let digitos = telefone.replacingOccurrences(of: "[^0-9]", with: "", options: .regularExpression)
        return digitos.count == 10 || digitos.count == 11
    }
    
    static func validarPlaca(_ placa: String) -> Bool {
        let placaLimpa = placa.replacingOccurrences(of: "-", with: "")
        let padraoAntigo = "^[A-Z]{3}[0-9]{4}$"
        let padraoMercosul = "^[A-Z]{3}[0-9][A-Z][0-9]{2}$"
        
        let predicateAntigo = NSPredicate(format: "SELF MATCHES %@", padraoAntigo)
        let predicateMercosul = NSPredicate(format: "SELF MATCHES %@", padraoMercosul)
        
        return predicateAntigo.evaluate(with: placaLimpa) || predicateMercosul.evaluate(with: placaLimpa)
    }
}

extension Date {
    func formatado(_ formato: String = "dd/MM/yyyy HH:mm") -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = formato
        formatter.locale = Locale(identifier: "pt_BR")
        return formatter.string(from: self)
    }
}

// MARK: - Persistence Manager

class PersistenceManager {
    static let shared = PersistenceManager()
    
    private let estacionamentosKey = "estacionamentos"
    private let estatisticasKey = "estatisticas"
    private let limiteRegistros = 1000
    
    func salvarEstacionamentos(_ estacionamentos: [Estacionamento]) {
        guard estacionamentos.count < limiteRegistros else {
            print("⚠️ Limite de registros excedido")
            return
        }
        
        if let encoded = try? JSONEncoder().encode(estacionamentos) {
            UserDefaults.standard.set(encoded, forKey: estacionamentosKey)
        }
    }
    
    func carregarEstacionamentos() -> [Estacionamento] {
        guard let data = UserDefaults.standard.data(forKey: estacionamentosKey),
              let decoded = try? JSONDecoder().decode([Estacionamento].self, from: data) else {
            return []
        }
        return decoded
    }
    
    func salvarEstatisticas(_ estatisticas: Estatisticas) {
        if let encoded = try? JSONEncoder().encode(estatisticas) {
            UserDefaults.standard.set(encoded, forKey: estatisticasKey)
        }
    }
    
    func carregarEstatisticas() -> Estatisticas {
        guard let data = UserDefaults.standard.data(forKey: estatisticasKey),
              let decoded = try? JSONDecoder().decode(Estatisticas.self, from: data) else {
            return Estatisticas(
                totalVeiculos: 0,
                carrosAtivos: 0,
                motosAtivas: 0,
                receitaTotal: 0,
                receitaHoje: 0,
                vagasDisponiveis: 50,
                vagasOcupadas: 0
            )
        }
        return decoded
    }
    
    func limparDados() {
        UserDefaults.standard.removeObject(forKey: estacionamentosKey)
        UserDefaults.standard.removeObject(forKey: estatisticasKey)
    }
}

// MARK: - ViewModels

class AuthViewModel: ObservableObject {
    @Published var isAuthenticated = false
    @Published var currentUser: User?
    @Published var errorMessage: String?
    @Published var isLoading = false
    
    func login(email: String, senha: String) {
        guard Validador.validarEmail(email) else {
            errorMessage = "Email inválido"
            return
        }
        
        guard senha.count >= 6 else {
            errorMessage = "Senha deve ter no mínimo 6 caracteres"
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            self.currentUser = User(
                id: UUID().uuidString,
                nome: "Usuário Teste",
                email: email,
                telefone: "(47) 99999-9999",
                tipo: .diarista,
                veiculosCadastrados: []
            )
            self.isAuthenticated = true
            self.isLoading = false
        }
    }
    
    func register(nome: String, email: String, telefone: String, senha: String, tipo: User.TipoUsuario) {
        guard !nome.isEmpty else {
            errorMessage = "Nome é obrigatório"
            return
        }
        
        guard Validador.validarEmail(email) else {
            errorMessage = "Email inválido"
            return
        }
        
        guard Validador.validarTelefone(telefone) else {
            errorMessage = "Telefone inválido"
            return
        }
        
        guard senha.count >= 6 else {
            errorMessage = "Senha deve ter no mínimo 6 caracteres"
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            self.currentUser = User(
                id: UUID().uuidString,
                nome: nome,
                email: email,
                telefone: telefone,
                tipo: tipo,
                veiculosCadastrados: []
            )
            self.isAuthenticated = true
            self.isLoading = false
        }
    }
    
    func recuperarSenha(email: String) {
        guard Validador.validarEmail(email) else {
            errorMessage = "Email inválido"
            return
        }
        
        isLoading = true
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            self.errorMessage = "✓ Email de recuperação enviado com sucesso!"
            self.isLoading = false
        }
    }
    
    func logout() {
        isAuthenticated = false
        currentUser = nil
    }
}

class ParkingViewModel: ObservableObject {
    @Published var estacionamentos: [Estacionamento] = []
    @Published var estatisticas: Estatisticas
    @Published var busca = ""
    @Published var filtroTipo: Veiculo.TipoVeiculo?
    @Published var mostrarNotificacao = false
    @Published var mensagemNotificacao = ""
    
    private var cancellables = Set<AnyCancellable>()
    private let persistence = PersistenceManager.shared
    
    init() {
        self.estatisticas = persistence.carregarEstatisticas()
        self.estacionamentos = persistence.carregarEstacionamentos()
        startTimer()
        verificarReceitaDiaria()
    }
    
    func startTimer() {
        Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }
    
    func verificarReceitaDiaria() {
        let calendar = Calendar.current
        let hoje = calendar.startOfDay(for: Date())
        
        let receitaHoje = estacionamentos
            .filter { est in
                guard let saida = est.saida else { return false }
                return calendar.isDate(saida, inSameDayAs: hoje)
            }
            .compactMap { $0.valorTotal }
            .reduce(0, +)
        
        estatisticas.receitaHoje = receitaHoje
        salvarDados()
    }
    
    var veiculosFiltrados: [Estacionamento] {
        var filtrados = estacionamentos
        
        if !busca.isEmpty {
            filtrados = filtrados.filter { est in
                est.veiculo.placa.lowercased().contains(busca.lowercased()) ||
                est.vaga.lowercased().contains(busca.lowercased()) ||
                (est.veiculo.modelo?.lowercased().contains(busca.lowercased()) ?? false)
            }
        }
        
        if let tipo = filtroTipo {
            filtrados = filtrados.filter { $0.veiculo.tipo == tipo }
        }
        
        return filtrados
    }
    
    func adicionarVeiculo(veiculo: Veiculo, vaga: String) {
        guard estatisticas.vagasDisponiveis > 0 else {
            mostrarNotificacao(mensagem: "❌ Não há vagas disponíveis!")
            return
        }
        
        guard Validador.validarPlaca(veiculo.placa) else {
            mostrarNotificacao(mensagem: "❌ Placa inválida! Use formato ABC-1234 ou ABC1D23")
            return
        }
        
        let veiculoJaEstacionado = estacionamentos.contains { est in
            est.veiculo.placa == veiculo.placa && est.saida == nil
        }
        
        if veiculoJaEstacionado {
            mostrarNotificacao(mensagem: "⚠️ Este veículo já está estacionado!")
            return
        }
        
        let vagaFinal = vaga.isEmpty ? encontrarVagaDisponivel() : vaga
        
        let novo = Estacionamento(
            id: UUID().uuidString,
            veiculo: veiculo,
            vaga: vagaFinal,
            entrada: Date(),
            saida: nil,
            valorTotal: nil,
            metodoPagamento: nil,
            pago: false
        )
        
        estacionamentos.insert(novo, at: 0)
        estatisticas.vagasOcupadas += 1
        estatisticas.vagasDisponiveis -= 1
        estatisticas.totalVeiculos += 1
        
        if veiculo.tipo == .carro {
            estatisticas.carrosAtivos += 1
        } else {
            estatisticas.motosAtivas += 1
        }
        
        salvarDados()
        mostrarNotificacao(mensagem: "✓ Veículo \(veiculo.placa) adicionado na vaga \(vagaFinal)!")
    }
    
    func encontrarVagaDisponivel() -> String {
        let vagasOcupadas = estacionamentos
            .filter { $0.saida == nil }
            .map { $0.vaga }
        
        let secoes = ["A", "B", "C", "D", "E"]
        
        for secao in secoes {
            for num in 1...10 {
                let vagaId = "\(secao)-\(String(format: "%02d", num))"
                if !vagasOcupadas.contains(vagaId) {
                    return vagaId
                }
            }
        }
        
        return "A-01"
    }
    
    func registrarSaida(estacionamento: Estacionamento, metodoPagamento: Estacionamento.MetodoPagamento) {
        if let index = estacionamentos.firstIndex(where: { $0.id == estacionamento.id }) {
            let valor = CalculadoraEstacionamento.calcularValor(
                tipo: estacionamento.veiculo.tipo,
                tempo: estacionamento.tempoEstacionado
            )
            
            estacionamentos[index].saida = Date()
            estacionamentos[index].valorTotal = valor
            estacionamentos[index].metodoPagamento = metodoPagamento
            estacionamentos[index].pago = true
            
            estatisticas.receitaTotal += valor
            estatisticas.receitaHoje += valor
            estatisticas.vagasOcupadas -= 1
            estatisticas.vagasDisponiveis += 1
            
            if estacionamento.veiculo.tipo == .carro {
                estatisticas.carrosAtivos -= 1
            } else {
                estatisticas.motosAtivas -= 1
            }
            
            salvarDados()
            mostrarNotificacao(mensagem: "✓ Saída registrada! Total: R$ \(String(format: "%.2f", valor))")
        }
    }
    
    func excluirEstacionamento(_ estacionamento: Estacionamento) {
        if let index = estacionamentos.firstIndex(where: { $0.id == estacionamento.id }) {
            let est = estacionamentos[index]
            
            if est.saida == nil {
                estatisticas.vagasOcupadas -= 1
                estatisticas.vagasDisponiveis += 1
                
                if est.veiculo.tipo == .carro {
                    estatisticas.carrosAtivos -= 1
                } else {
                    estatisticas.motosAtivas -= 1
                }
            }
            
            estacionamentos.remove(at: index)
            salvarDados()
            mostrarNotificacao(mensagem: "✓ Registro excluído")
        }
    }
    
    func limparHistorico() {
        let ativos = estacionamentos.filter { $0.saida == nil }
        estacionamentos = ativos
        salvarDados()
        mostrarNotificacao(mensagem: "✓ Histórico limpo!")
    }
    
    func resetarDados() {
        estacionamentos.removeAll()
        estatisticas = Estatisticas(
            totalVeiculos: 0,
            carrosAtivos: 0,
            motosAtivas: 0,
            receitaTotal: 0,
            receitaHoje: 0,
            vagasDisponiveis: 50,
            vagasOcupadas: 0
        )
        persistence.limparDados()
        mostrarNotificacao(mensagem: "✓ Todos os dados foram resetados!")
    }
    
    private func salvarDados() {
        persistence.salvarEstacionamentos(estacionamentos)
        persistence.salvarEstatisticas(estatisticas)
    }
    
    private func mostrarNotificacao(mensagem: String) {
        mensagemNotificacao = mensagem
        mostrarNotificacao = true
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            self.mostrarNotificacao = false
        }
    }
}

// MARK: - Main Views

struct ContentView: View {
    @StateObject private var authVM = AuthViewModel()
    
    var body: some View {
        Group {
            if authVM.isAuthenticated {
                MainTabView()
                    .environmentObject(authVM)
            } else {
                LoginView()
                    .environmentObject(authVM)
            }
        }
    }
}

struct LoginView: View {
    @EnvironmentObject var authVM: AuthViewModel
    @State private var email = ""
    @State private var senha = ""
    @State private var mostrarCadastro = false
    @State private var mostrarRecuperacao = false
    @State private var senhaVisivel = false
    
    var body: some View {
        NavigationView {
            ZStack {
                LinearGradient(
                    colors: [Color.blue, Color.blue.opacity(0.7)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(spacing: 25) {
                            Spacer(minLength: 60)
                            
                            VStack(spacing: 15) {
                                Image(systemName: "car.fill")
                                    .font(.system(size: 80))
                                    .foregroundColor(.white)
                                    .accessibilityLabel("Ícone de estacionamento")
                                
                                Text("Estacionamento")
                                    .font(.largeTitle)
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                                
                                Text("Sistema de Gerenciamento")
                                    .font(.subheadline)
                                    .foregroundColor(.white.opacity(0.9))
                            }
                            .padding(.bottom, 30)
                            
                            VStack(spacing: 15) {
                                TextField("Email", text: $email)
                                    .textFieldStyle(ModernTextFieldStyle())
                                    .autocapitalization(.none)
                                    .keyboardType(.emailAddress)
                                    .textContentType(.emailAddress)
                                    .accessibilityLabel("Campo de email")
                                
                                HStack {
                                    Group {
                                        if senhaVisivel {
                                            TextField("Senha", text: $senha)
                                        } else {
                                            SecureField("Senha", text: $senha)
                                        }
                                    }
                                    .textContentType(.password)
                                    .foregroundColor(.primary)
                                    
                                    Button(action: { senhaVisivel.toggle() }) {
                                        Image(systemName: senhaVisivel ? "eye.slash.fill" : "eye.fill")
                                            .foregroundColor(.gray)
                                    }
                                    .accessibilityLabel(senhaVisivel ? "Ocultar senha" : "Mostrar senha")
                                }
                                .padding()
                                .background(Color(.systemBackground))
                                .cornerRadius(12)
                                .shadow(color: .black.opacity(0.1), radius: 5)
                                
                                if let error = authVM.errorMessage {
                                    HStack(spacing: 8) {
                                        Image(systemName: error.contains("✓") ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                            .foregroundColor(error.contains("✓") ? .green : .red)
                                        Text(error)
                                            .foregroundColor(error.contains("✓") ? .green : .red)
                                    }
                                    .font(.caption)
                                    .padding(.horizontal)
                                }
                                
                                Button(action: {
                                    authVM.login(email: email, senha: senha)
                                }) {
                                    HStack {
                                        if authVM.isLoading {
                                            ProgressView()
                                                .progressViewStyle(CircularProgressViewStyle(tint: .blue))
                                        } else {
                                            Text("Entrar")
                                                .fontWeight(.semibold)
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 50)
                                }
                                .background(Color(.systemBackground))
                                .foregroundColor(.blue)
                                .cornerRadius(12)
                                .disabled(email.isEmpty || senha.isEmpty || authVM.isLoading)
                                .opacity(email.isEmpty || senha.isEmpty ? 0.6 : 1)
                                .accessibilityLabel("Botão de login")
                                
                                Button("Esqueceu a senha?") {
                                    mostrarRecuperacao = true
                                }
                                .foregroundColor(.white)
                                .font(.subheadline)
                                
                                Divider()
                                    .background(Color.white.opacity(0.5))
                                    .padding(.vertical, 10)
                                
                                Button(action: {
                                    mostrarCadastro = true
                                }) {
                                    HStack {
                                        Image(systemName: "person.badge.plus")
                                        Text("Criar nova conta")
                                    }
                                    .fontWeight(.semibold)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 50)
                                    .background(Color.white.opacity(0.2))
                                    .foregroundColor(.white)
                                    .cornerRadius(12)
                                }
                                .accessibilityLabel("Criar nova conta")
                            }
                            .padding(.horizontal, 30)
                            
                            Spacer(minLength: 40)
                        }
                    }
                    
                    // Marca registrada fixada no rodapé
                    VStack(spacing: 4) {
                        Divider()
                            .background(Color.white.opacity(0.3))
                        
                        HStack(spacing: 4) {
                            Text("©")
                                .font(.caption2)
                                .foregroundColor(.white.opacity(0.7))
                            Text("Marcio Ramos")
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundColor(.white.opacity(0.8))
                        }
                        .padding(.vertical, 12)
                    }
                    .background(Color.blue.opacity(0.3))
                }
            }
            .sheet(isPresented: $mostrarCadastro) {
                CadastroView()
            }
            .sheet(isPresented: $mostrarRecuperacao) {
                RecuperarSenhaView()
            }
        }
    }
}

struct CadastroView: View {
    @EnvironmentObject var authVM: AuthViewModel
    @Environment(\.dismiss) var dismiss
    @State private var nome = ""
    @State private var email = ""
    @State private var telefone = ""
    @State private var senha = ""
    @State private var confirmarSenha = ""
    @State private var tipoUsuario: User.TipoUsuario = .diarista
    @State private var senhaVisivel = false
    @State private var confirmarSenhaVisivel = false
    
    var senhasCoinciden: Bool {
        !senha.isEmpty && senha == confirmarSenha
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Dados Pessoais")) {
                    TextField("Nome completo", text: $nome)
                        .textContentType(.name)
                    TextField("Email", text: $email)
                        .autocapitalization(.none)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                    TextField("Telefone", text: $telefone)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                        .onChange(of: telefone) { oldValue, newValue in
                            telefone = formatarTelefone(newValue)
                        }
                }
                
                Section(header: Text("Tipo de Usuário")) {
                    Picker("Tipo", selection: $tipoUsuario) {
                        Text("Diarista").tag(User.TipoUsuario.diarista)
                        Text("Mensalista").tag(User.TipoUsuario.mensalista)
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    
                    if tipoUsuario == .mensalista {
                        Text("Plano mensal com valor fixo e vaga reservada")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                }
                
                Section(header: Text("Senha"), footer: Text("Mínimo 6 caracteres")) {
                    HStack {
                        if senhaVisivel {
                            TextField("Senha", text: $senha)
                        } else {
                            SecureField("Senha", text: $senha)
                        }
                        Button(action: { senhaVisivel.toggle() }) {
                            Image(systemName: senhaVisivel ? "eye.slash.fill" : "eye.fill")
                                .foregroundColor(.gray)
                        }
                    }
                    
                    HStack {
                        if confirmarSenhaVisivel {
                            TextField("Confirmar senha", text: $confirmarSenha)
                        } else {
                            SecureField("Confirmar senha", text: $confirmarSenha)
                        }
                        Button(action: { confirmarSenhaVisivel.toggle() }) {
                            Image(systemName: confirmarSenhaVisivel ? "eye.slash.fill" : "eye.fill")
                                .foregroundColor(.gray)
                        }
                    }
                    
                    if !senha.isEmpty && !confirmarSenha.isEmpty {
                        HStack {
                            Image(systemName: senhasCoinciden ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundColor(senhasCoinciden ? .green : .red)
                            Text(senhasCoinciden ? "Senhas coincidem" : "Senhas não coincidem")
                                .font(.caption)
                                .foregroundColor(senhasCoinciden ? .green : .red)
                        }
                    }
                }
                
                Section {
                    Button(action: {
                        authVM.register(nome: nome, email: email, telefone: telefone, senha: senha, tipo: tipoUsuario)
                        if authVM.isAuthenticated {
                            dismiss()
                        }
                    }) {
                        HStack {
                            Spacer()
                            if authVM.isLoading {
                                ProgressView()
                            } else {
                                Text("Cadastrar")
                                    .fontWeight(.semibold)
                            }
                            Spacer()
                        }
                    }
                    .disabled(nome.isEmpty || email.isEmpty || senha.isEmpty || !senhasCoinciden || authVM.isLoading)
                }
                
                if let error = authVM.errorMessage, !authVM.isAuthenticated {
                    Section {
                        Text(error)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }
            }
            .navigationTitle("Cadastro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancelar") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    func formatarTelefone(_ numero: String) -> String {
        let digitos = numero.replacingOccurrences(of: "[^0-9]", with: "", options: .regularExpression)
        
        if digitos.count <= 2 {
            return "(\(digitos)"
        } else if digitos.count <= 7 {
            let ddd = digitos.prefix(2)
            let resto = digitos.dropFirst(2)
            return "(\(ddd)) \(resto)"
        } else if digitos.count <= 11 {
            let ddd = digitos.prefix(2)
            let meio = digitos.dropFirst(2).prefix(5)
            let fim = digitos.dropFirst(7)
            return "(\(ddd)) \(meio)-\(fim)"
        }
        
        return telefone
    }
}

struct RecuperarSenhaView: View {
    @EnvironmentObject var authVM: AuthViewModel
    @Environment(\.dismiss) var dismiss
    @State private var email = ""
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Image(systemName: "lock.rotation")
                    .font(.system(size: 60))
                    .foregroundColor(.blue)
                    .padding()
                
                Text("Recuperar Senha")
                    .font(.title)
                    .fontWeight(.bold)
                
                Text("Digite seu email para receber o link de recuperação")
                    .multilineTextAlignment(.center)
                    .foregroundColor(.gray)
                    .padding(.horizontal)
                
                TextField("Email", text: $email)
                    .textFieldStyle(ModernTextFieldStyle())
                    .padding(.horizontal)
                    .autocapitalization(.none)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                
                if let error = authVM.errorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: error.contains("✓") ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundColor(error.contains("✓") ? .green : .red)
                        Text(error)
                            .foregroundColor(error.contains("✓") ? .green : .red)
                    }
                    .font(.caption)
                    .padding(.horizontal)
                }
                
                Button(action: {
                    authVM.recuperarSenha(email: email)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        dismiss()
                    }
                }) {
                    Text("Enviar")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
                .padding(.horizontal)
                .disabled(email.isEmpty || authVM.isLoading)
                
                Spacer()
            }
            .padding(.top, 50)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Voltar") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct MainTabView: View {
    @StateObject private var parkingVM = ParkingViewModel()
    
    var body: some View {
        ZStack {
            TabView {
                HomeView()
                    .environmentObject(parkingVM)
                    .tabItem {
                        Label("Início", systemImage: "house.fill")
                    }
                
                VagasView()
                    .environmentObject(parkingVM)
                    .tabItem {
                        Label("Vagas", systemImage: "square.grid.2x2.fill")
                    }
                
                HistoricoView()
                    .environmentObject(parkingVM)
                    .tabItem {
                        Label("Histórico", systemImage: "clock.fill")
                    }
                
                EstatisticasView()
                    .environmentObject(parkingVM)
                    .tabItem {
                        Label("Estatísticas", systemImage: "chart.bar.fill")
                    }
                
                PerfilView()
                    .environmentObject(parkingVM)
                    .tabItem {
                        Label("Perfil", systemImage: "person.fill")
                    }
            }
            
            if parkingVM.mostrarNotificacao {
                VStack {
                    Spacer()
                    NotificacaoView(mensagem: parkingVM.mensagemNotificacao)
                        .transition(.move(edge: .bottom))
                        .padding()
                }
                .animation(.spring(), value: parkingVM.mostrarNotificacao)
            }
        }
    }
}

struct HomeView: View {
    @EnvironmentObject var parkingVM: ParkingViewModel
    @State private var mostrarAdicionar = false
    
    var veiculosAtivos: [Estacionamento] {
        parkingVM.estacionamentos.filter { $0.saida == nil }
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    HStack(spacing: 15) {
                        DashboardCard(
                            titulo: "Carros",
                            valor: "\(parkingVM.estatisticas.carrosAtivos)",
                            icone: "car.fill",
                            cor: .blue
                        )
                        
                        DashboardCard(
                            titulo: "Motos",
                            valor: "\(parkingVM.estatisticas.motosAtivas)",
                            icone: "bicycle",
                            cor: .orange
                        )
                    }
                    .padding(.horizontal)
                    
                    HStack(spacing: 15) {
                        DashboardCard(
                            titulo: "Disponíveis",
                            valor: "\(parkingVM.estatisticas.vagasDisponiveis)",
                            icone: "checkmark.circle.fill",
                            cor: .green
                        )
                        
                        DashboardCard(
                            titulo: "Receita Hoje",
                            valor: "R$ \(String(format: "%.2f", parkingVM.estatisticas.receitaHoje))",
                            icone: "dollarsign.circle.fill",
                            cor: .purple
                        )
                    }
                    .padding(.horizontal)
                    
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Veículos Ativos")
                                .font(.headline)
                            Spacer()
                            Text("\(veiculosAtivos.count)")
                                .font(.headline)
                                .foregroundColor(.blue)
                        }
                        .padding(.horizontal)
                        
                        if veiculosAtivos.isEmpty {
                            VStack(spacing: 15) {
                                Spacer()
                                    .frame(height: 40)
                                
                                Image(systemName: "car.circle")
                                    .font(.system(size: 60))
                                    .foregroundColor(.gray.opacity(0.5))
                                
                                Text("Nenhum veículo estacionado")
                                    .font(.headline)
                                    .foregroundColor(.primary)
                                
                                Text("Toque no + para adicionar")
                                    .font(.subheadline)
                                    .foregroundColor(.gray)
                                
                                Button(action: { mostrarAdicionar = true }) {
                                    HStack {
                                        Image(systemName: "plus.circle.fill")
                                        Text("Adicionar Veículo")
                                    }
                                    .fontWeight(.semibold)
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 24)
                                    .padding(.vertical, 12)
                                    .background(Color.blue)
                                    .cornerRadius(25)
                                }
                                .padding(.top, 10)
                                
                                Spacer()
                                    .frame(height: 40)
                            }
                            .frame(maxWidth: .infinity)
                        } else {
                            ForEach(veiculosAtivos) { est in
                                VeiculoCard(estacionamento: est)
                            }
                        }
                    }
                }
                .padding(.vertical)
            }
            .navigationTitle("Estacionamento")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { mostrarAdicionar = true }) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundColor(.blue)
                    }
                    .accessibilityLabel("Adicionar veículo")
                }
            }
            .sheet(isPresented: $mostrarAdicionar) {
                AdicionarVeiculoView()
            }
        }
    }
}

struct VagasView: View {
    @EnvironmentObject var parkingVM: ParkingViewModel
    
    let columns = [
        GridItem(.adaptive(minimum: 70), spacing: 10)
    ]
    
    var vagasOcupadasDetalhes: [String] {
        parkingVM.estacionamentos
            .filter { $0.saida == nil }
            .map { $0.vaga }
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    HStack(spacing: 20) {
                        VStack {
                            Text("\(parkingVM.estatisticas.vagasDisponiveis)")
                                .font(.system(size: 40, weight: .bold))
                                .foregroundColor(.green)
                            Text("Disponíveis")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.green.opacity(0.1))
                        .cornerRadius(12)
                        
                        VStack {
                            Text("\(parkingVM.estatisticas.vagasOcupadas)")
                                .font(.system(size: 40, weight: .bold))
                                .foregroundColor(.red)
                            Text("Ocupadas")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(12)
                    }
                    .padding(.horizontal)
                    
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Circle()
                                .fill(Color.green)
                                .frame(width: 12, height: 12)
                            Text("Disponível")
                                .font(.caption)
                            
                            Spacer()
                            
                            Circle()
                                .fill(Color.red)
                                .frame(width: 12, height: 12)
                            Text("Ocupada")
                                .font(.caption)
                        }
                        .padding(.horizontal)
                    }
                    
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(1...50, id: \.self) { num in
                            let vagaId = gerarIdVaga(numero: num)
                            let ocupada = vagasOcupadasDetalhes.contains(vagaId)
                            VagaCell(numero: num, vagaId: vagaId, ocupada: ocupada)
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Mapa de Vagas")
        }
    }
    
    func gerarIdVaga(numero: Int) -> String {
        let secao = (numero - 1) / 10
        let secoes = ["A", "B", "C", "D", "E"]
        let numNaSecao = ((numero - 1) % 10) + 1
        return "\(secoes[secao])-\(String(format: "%02d", numNaSecao))"
    }
}

struct HistoricoView: View {
    @EnvironmentObject var parkingVM: ParkingViewModel
    @State private var mostrarConfirmacao = false
    
    var historicoCompleto: [Estacionamento] {
        parkingVM.veiculosFiltrados.sorted { est1, est2 in
            if est1.saida == nil && est2.saida != nil {
                return true
            } else if est1.saida != nil && est2.saida == nil {
                return false
            } else {
                return est1.entrada > est2.entrada
            }
        }
    }
    
    var body: some View {
        NavigationView {
            VStack {
                if !parkingVM.busca.isEmpty || parkingVM.filtroTipo != nil {
                    HStack {
                        if parkingVM.filtroTipo != nil {
                            Button(action: { parkingVM.filtroTipo = nil }) {
                                HStack(spacing: 5) {
                                    Text(parkingVM.filtroTipo?.rawValue ?? "")
                                        .font(.caption)
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.blue.opacity(0.2))
                                .foregroundColor(.blue)
                                .cornerRadius(15)
                            }
                        }
                        Spacer()
                        Text("\(historicoCompleto.count) resultado(s)")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    .padding(.horizontal)
                }
                
                if historicoCompleto.isEmpty {
                    EmptyStateView(
                        icone: "doc.text.magnifyingglass",
                        titulo: "Nenhum registro encontrado",
                        descricao: parkingVM.busca.isEmpty ? "Adicione veículos para começar" : "Tente uma busca diferente",
                        acao: nil
                    )
                } else {
                    List {
                        ForEach(historicoCompleto) { est in
                            HistoricoCard(estacionamento: est)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        parkingVM.excluirEstacionamento(est)
                                    } label: {
                                        Label("Excluir", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    .listStyle(PlainListStyle())
                }
            }
            .navigationTitle("Histórico")
            .searchable(text: $parkingVM.busca, prompt: "Buscar por placa, vaga ou modelo")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button(action: { parkingVM.filtroTipo = .carro }) {
                            Label("Carros", systemImage: "car.fill")
                        }
                        Button(action: { parkingVM.filtroTipo = .moto }) {
                            Label("Motos", systemImage: "bicycle")
                        }
                        Button(action: { parkingVM.filtroTipo = nil }) {
                            Label("Todos", systemImage: "clear")
                        }
                        
                        Divider()
                        
                        Button(role: .destructive, action: { mostrarConfirmacao = true }) {
                            Label("Limpar Histórico", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .foregroundColor(.blue)
                    }
                }
            }
            .alert("Limpar Histórico", isPresented: $mostrarConfirmacao) {
                Button("Cancelar", role: .cancel) { }
                Button("Limpar", role: .destructive) {
                    parkingVM.limparHistorico()
                }
            } message: {
                Text("Isso removerá todos os registros finalizados. Veículos ativos serão mantidos.")
            }
        }
    }
}

struct EstatisticasView: View {
    @EnvironmentObject var parkingVM: ParkingViewModel
    @State private var mostrarResetar = false
    
    var taxaOcupacao: Double {
        CalculadoraEstacionamento.calcularTaxaOcupacao(
            ocupadas: parkingVM.estatisticas.vagasOcupadas,
            total: 50
        )
    }
    
    var receitaMedia: Double {
        guard parkingVM.estatisticas.totalVeiculos > 0 else { return 0 }
        return parkingVM.estatisticas.receitaTotal / Double(parkingVM.estatisticas.totalVeiculos)
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    GroupBox(label: Label("Receita", systemImage: "dollarsign.circle.fill")) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Total:")
                                Spacer()
                                Text("R$ \(String(format: "%.2f", parkingVM.estatisticas.receitaTotal))")
                                    .fontWeight(.bold)
                                    .foregroundColor(.green)
                            }
                            Divider()
                            HStack {
                                Text("Hoje:")
                                Spacer()
                                Text("R$ \(String(format: "%.2f", parkingVM.estatisticas.receitaHoje))")
                                    .fontWeight(.bold)
                                    .foregroundColor(.blue)
                            }
                            Divider()
                            HStack {
                                Text("Média por veículo:")
                                Spacer()
                                Text("R$ \(String(format: "%.2f", receitaMedia))")
                                    .fontWeight(.bold)
                                    .foregroundColor(.purple)
                            }
                        }
                        .padding(.vertical, 5)
                    }
                    .padding(.horizontal)
                    
                    GroupBox(label: Label("Veículos", systemImage: "car.2.fill")) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Total processados:")
                                Spacer()
                                Text("\(parkingVM.estatisticas.totalVeiculos)")
                                    .fontWeight(.bold)
                            }
                            Divider()
                            HStack {
                                Text("Carros ativos:")
                                Spacer()
                                Text("\(parkingVM.estatisticas.carrosAtivos)")
                                    .fontWeight(.bold)
                                    .foregroundColor(.blue)
                            }
                            HStack {
                                Text("Motos ativas:")
                                Spacer()
                                Text("\(parkingVM.estatisticas.motosAtivas)")
                                    .fontWeight(.bold)
                                    .foregroundColor(.orange)
                            }
                        }
                        .padding(.vertical, 5)
                    }
                    .padding(.horizontal)
                    
                    GroupBox(label: Label("Ocupação", systemImage: "chart.pie.fill")) {
                        VStack(alignment: .leading, spacing: 15) {
                            HStack {
                                Text("Taxa de ocupação:")
                                Spacer()
                                Text("\(String(format: "%.1f", taxaOcupacao))%")
                                    .fontWeight(.bold)
                                    .foregroundColor(taxaOcupacao > 80 ? .red : taxaOcupacao > 50 ? .orange : .green)
                            }
                            
                            GeometryReader { geometry in
                                ZStack(alignment: .leading) {
                                    Rectangle()
                                        .fill(Color.gray.opacity(0.2))
                                        .frame(height: 20)
                                        .cornerRadius(10)
                                    
                                    Rectangle()
                                        .fill(taxaOcupacao > 80 ? Color.red : taxaOcupacao > 50 ? Color.orange : Color.green)
                                        .frame(width: geometry.size.width * (taxaOcupacao / 100), height: 20)
                                        .cornerRadius(10)
                                }
                            }
                            .frame(height: 20)
                            
                            HStack {
                                VStack(alignment: .leading) {
                                    Text("\(parkingVM.estatisticas.vagasOcupadas)")
                                        .font(.title3)
                                        .fontWeight(.bold)
                                    Text("Ocupadas")
                                        .font(.caption)
                                        .foregroundColor(.gray)
                                }
                                Spacer()
                                VStack(alignment: .trailing) {
                                    Text("\(parkingVM.estatisticas.vagasDisponiveis)")
                                        .font(.title3)
                                        .fontWeight(.bold)
                                    Text("Disponíveis")
                                        .font(.caption)
                                        .foregroundColor(.gray)
                                }
                            }
                        }
                        .padding(.vertical, 5)
                    }
                    .padding(.horizontal)
                    
                    GroupBox(label: Label("Histórico Recente", systemImage: "clock.fill")) {
                        VStack(spacing: 10) {
                            if parkingVM.estacionamentos.isEmpty {
                                Text("Nenhum registro ainda")
                                    .foregroundColor(.gray)
                                    .padding()
                            } else {
                                ForEach(parkingVM.estacionamentos.prefix(5)) { est in
                                    HStack {
                                        VStack(alignment: .leading) {
                                            Text(est.veiculo.placa)
                                                .fontWeight(.semibold)
                                            Text(est.vaga)
                                                .font(.caption)
                                                .foregroundColor(.gray)
                                        }
                                        Spacer()
                                        if let valor = est.valorTotal {
                                            VStack(alignment: .trailing) {
                                                Text("R$ \(String(format: "%.2f", valor))")
                                                    .foregroundColor(.green)
                                                    .fontWeight(.semibold)
                                                Text("Pago")
                                                    .font(.caption)
                                                    .foregroundColor(.gray)
                                            }
                                        } else {
                                            VStack(alignment: .trailing) {
                                                Text(est.tempoFormatado)
                                                    .foregroundColor(.blue)
                                                    .fontWeight(.semibold)
                                                Text("Ativo")
                                                    .font(.caption)
                                                    .foregroundColor(.blue)
                                            }
                                        }
                                    }
                                    if est.id != parkingVM.estacionamentos.prefix(5).last?.id {
                                        Divider()
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 5)
                    }
                    .padding(.horizontal)
                    
                    Button(action: { mostrarResetar = true }) {
                        HStack {
                            Image(systemName: "arrow.counterclockwise.circle.fill")
                            Text("Resetar Todos os Dados")
                        }
                        .foregroundColor(.red)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(12)
                    }
                    .padding(.horizontal)
                }
                .padding(.vertical)
            }
            .navigationTitle("Estatísticas")
            .alert("Resetar Dados", isPresented: $mostrarResetar) {
                Button("Cancelar", role: .cancel) { }
                Button("Resetar", role: .destructive) {
                    parkingVM.resetarDados()
                }
            } message: {
                Text("Isso removerá TODOS os dados do aplicativo, incluindo veículos ativos, histórico e estatísticas. Esta ação não pode ser desfeita.")
            }
        }
    }
}

struct PerfilView: View {
    @EnvironmentObject var authVM: AuthViewModel
    @EnvironmentObject var parkingVM: ParkingViewModel
    
    var body: some View {
        NavigationView {
            List {
                Section {
                    HStack(spacing: 15) {
                        ZStack {
                            Circle()
                                .fill(Color.blue.opacity(0.1))
                                .frame(width: 70, height: 70)
                            
                            Text(authVM.currentUser?.nome.prefix(1).uppercased() ?? "U")
                                .font(.system(size: 30, weight: .bold))
                                .foregroundColor(.blue)
                        }
                        
                        VStack(alignment: .leading, spacing: 5) {
                            Text(authVM.currentUser?.nome ?? "Usuário")
                                .font(.headline)
                            Text(authVM.currentUser?.email ?? "")
                                .font(.caption)
                                .foregroundColor(.gray)
                            
                            HStack(spacing: 5) {
                                Image(systemName: "crown.fill")
                                    .font(.caption)
                                    .foregroundColor(.orange)
                                Text(authVM.currentUser?.tipo.rawValue.capitalized ?? "")
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.orange)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.orange.opacity(0.1))
                            .cornerRadius(8)
                        }
                    }
                    .padding(.vertical, 10)
                }
                
                Section(header: Text("Informações de Contato")) {
                    HStack {
                        Image(systemName: "phone.fill")
                            .foregroundColor(.blue)
                            .frame(width: 25)
                        Text("Telefone")
                        Spacer()
                        Text(authVM.currentUser?.telefone ?? "")
                            .foregroundColor(.gray)
                    }
                    
                    HStack {
                        Image(systemName: "envelope.fill")
                            .foregroundColor(.blue)
                            .frame(width: 25)
                        Text("Email")
                        Spacer()
                        Text(authVM.currentUser?.email ?? "")
                            .foregroundColor(.gray)
                            .lineLimit(1)
                    }
                }
                
                Section(header: Text("Estatísticas Pessoais")) {
                    HStack {
                        Image(systemName: "car.fill")
                            .foregroundColor(.blue)
                            .frame(width: 25)
                        Text("Veículos cadastrados")
                        Spacer()
                        Text("\(authVM.currentUser?.veiculosCadastrados.count ?? 0)")
                            .foregroundColor(.gray)
                    }
                }
                
                Section(header: Text("Configurações")) {
                    NavigationLink(destination: ConfiguracoesView()) {
                        HStack {
                            Image(systemName: "gearshape.fill")
                                .foregroundColor(.blue)
                                .frame(width: 25)
                            Text("Preferências")
                        }
                    }
                    
                    NavigationLink(destination: SobreView()) {
                        HStack {
                            Image(systemName: "info.circle.fill")
                                .foregroundColor(.blue)
                                .frame(width: 25)
                            Text("Sobre o App")
                        }
                    }
                }
                
                Section {
                    Button(action: {
                        authVM.logout()
                    }) {
                        HStack {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .foregroundColor(.red)
                                .frame(width: 25)
                            Text("Sair")
                                .foregroundColor(.red)
                        }
                    }
                }
            }
            .navigationTitle("Perfil")
        }
    }
}

struct ConfiguracoesView: View {
    @AppStorage("notificacoesAtivas") private var notificacoesAtivas = true
    @AppStorage("taxaCarro") private var taxaCarro = 5.0
    @AppStorage("taxaMoto") private var taxaMoto = 3.0
    
    var body: some View {
        Form {
            Section(header: Text("Notificações")) {
                Toggle("Ativar notificações", isOn: $notificacoesAtivas)
            }
            
            Section(header: Text("Valores"), footer: Text("Taxa por hora de estacionamento")) {
                HStack {
                    Text("Carro:")
                    Spacer()
                    Text("R$ \(String(format: "%.2f", taxaCarro))/hora")
                        .foregroundColor(.gray)
                }
                
                HStack {
                    Text("Moto:")
                    Spacer()
                    Text("R$ \(String(format: "%.2f", taxaMoto))/hora")
                        .foregroundColor(.gray)
                }
            }
        }
        .navigationTitle("Configurações")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SobreView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 25) {
                Image(systemName: "car.fill")
                    .font(.system(size: 80))
                    .foregroundColor(.blue)
                    .padding()
                
                Text("Estacionamento")
                    .font(.title)
                    .fontWeight(.bold)
                
                Text("Versão 2.0 Pro")
                    .font(.subheadline)
                    .foregroundColor(.gray)
                
                VStack(alignment: .leading, spacing: 15) {
                    Text("Funcionalidades:")
                        .font(.headline)
                    
                    FeatureRow(icon: "checkmark.circle.fill", text: "Gestão completa de vagas")
                    FeatureRow(icon: "checkmark.circle.fill", text: "Controle de entrada e saída")
                    FeatureRow(icon: "checkmark.circle.fill", text: "Estatísticas em tempo real")
                    FeatureRow(icon: "checkmark.circle.fill", text: "Histórico detalhado")
                    FeatureRow(icon: "checkmark.circle.fill", text: "Múltiplos métodos de pagamento")
                    FeatureRow(icon: "checkmark.circle.fill", text: "Busca e filtros avançados")
                    FeatureRow(icon: "checkmark.circle.fill", text: "Suporte ao Dark Mode")
                    FeatureRow(icon: "checkmark.circle.fill", text: "Interface acessível")
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(12)
                .padding(.horizontal)
                
                Text("© 2025 Sistema de Estacionamento")
                    .font(.caption)
                    .foregroundColor(.gray)
                    .padding()
            }
            .padding(.vertical)
        }
        .navigationTitle("Sobre")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct FeatureRow: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundColor(.green)
            Text(text)
                .font(.subheadline)
        }
    }
}

struct AdicionarVeiculoView: View {
    @EnvironmentObject var parkingVM: ParkingViewModel
    @Environment(\.dismiss) var dismiss
    @State private var placa = ""
    @State private var tipo: Veiculo.TipoVeiculo = .carro
    @State private var modelo = ""
    @State private var cor = ""
    @State private var vaga = ""
    @State private var vagaAutomatica = true
    
    var placaValida: Bool {
        Validador.validarPlaca(placa)
    }
    
    var proximaVaga: String {
        parkingVM.encontrarVagaDisponivel()
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Dados do Veículo")) {
                    HStack {
                        TextField("Placa (ABC-1234)", text: $placa)
                            .autocapitalization(.allCharacters)
                            .textContentType(.none)
                            .onChange(of: placa) { oldValue, newValue in
                                placa = newValue.uppercased()
                            }
                        
                        if !placa.isEmpty {
                            Image(systemName: placaValida ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundColor(placaValida ? .green : .red)
                        }
                    }
                    
                    if !placa.isEmpty && !placaValida {
                        Text("Formato: ABC-1234 ou ABC1D23")
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                    
                    Picker("Tipo", selection: $tipo) {
                        ForEach(Veiculo.TipoVeiculo.allCases, id: \.self) { tipoVeiculo in
                            Text(tipoVeiculo.rawValue).tag(tipoVeiculo)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    
                    HStack {
                        Image(systemName: tipo == .carro ? "car.fill" : "bicycle")
                            .font(.title2)
                            .foregroundColor(tipo == .carro ? .blue : .orange)
                        Text("Tipo selecionado: \(tipo.rawValue)")
                            .foregroundColor(.gray)
                    }
                    
                    TextField("Modelo (opcional)", text: $modelo)
                        .textContentType(.none)
                    TextField("Cor (opcional)", text: $cor)
                        .textContentType(.none)
                }
                
                Section(header: Text("Vaga")) {
                    Toggle("Atribuir vaga automaticamente", isOn: $vagaAutomatica)
                    
                    if vagaAutomatica {
                        HStack {
                            Image(systemName: "parkingsign.circle.fill")
                                .foregroundColor(.green)
                            Text("Próxima vaga disponível:")
                            Spacer()
                            Text(proximaVaga)
                                .fontWeight(.bold)
                                .foregroundColor(.green)
                        }
                    } else {
                        TextField("Número da vaga (ex: A-15)", text: $vaga)
                            .autocapitalization(.allCharacters)
                            .textContentType(.none)
                            .onChange(of: vaga) { oldValue, newValue in
                                vaga = newValue.uppercased()
                            }
                        
                        Text("Formato: A-01, B-15, etc.")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                }
                
                Section(header: Text("Resumo")) {
                    HStack {
                        Text("Taxa por hora:")
                        Spacer()
                        Text("R$ \(tipo == .carro ? "5,00" : "3,00")")
                            .fontWeight(.semibold)
                            .foregroundColor(tipo == .carro ? .blue : .orange)
                    }
                    
                    HStack {
                        Text("Vagas disponíveis:")
                        Spacer()
                        Text("\(parkingVM.estatisticas.vagasDisponiveis)")
                            .fontWeight(.semibold)
                            .foregroundColor(parkingVM.estatisticas.vagasDisponiveis > 10 ? .green : .orange)
                    }
                }
                
                Section {
                    Button(action: {
                        let veiculo = Veiculo(
                            id: UUID().uuidString,
                            placa: placa,
                            tipo: tipo,
                            modelo: modelo.isEmpty ? nil : modelo,
                            cor: cor.isEmpty ? nil : cor
                        )
                        parkingVM.adicionarVeiculo(veiculo: veiculo, vaga: vagaAutomatica ? "" : vaga)
                        dismiss()
                    }) {
                        HStack {
                            Spacer()
                            Image(systemName: "checkmark.circle.fill")
                            Text("Adicionar Veículo")
                                .fontWeight(.semibold)
                            Spacer()
                        }
                    }
                    .disabled(!placaValida || (!vagaAutomatica && vaga.isEmpty))
                }
            }
            .navigationTitle("Novo Veículo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancelar") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Component Views

struct DashboardCard: View {
    let titulo: String
    let valor: String
    let icone: String
    let cor: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: icone)
                    .font(.title2)
                    .foregroundColor(cor)
                Spacer()
            }
            Text(valor)
                .font(.title)
                .fontWeight(.bold)
            Text(titulo)
                .font(.caption)
                .foregroundColor(.gray)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cor.opacity(0.1))
        .cornerRadius(12)
    }
}

struct VeiculoCard: View {
    let estacionamento: Estacionamento
    @EnvironmentObject var parkingVM: ParkingViewModel
    @State private var mostrarPagamento = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                ZStack {
                    Circle()
                        .fill(estacionamento.veiculo.tipo == .carro ? Color.blue.opacity(0.1) : Color.orange.opacity(0.1))
                        .frame(width: 50, height: 50)
                    
                    Image(systemName: estacionamento.veiculo.tipo == .carro ? "car.fill" : "bicycle")
                        .font(.title3)
                        .foregroundColor(estacionamento.veiculo.tipo == .carro ? .blue : .orange)
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(estacionamento.veiculo.placa)
                        .font(.headline)
                        .fontWeight(.bold)
                    
                    HStack(spacing: 8) {
                        Label(estacionamento.vaga, systemImage: "parkingsign.circle.fill")
                            .font(.caption)
                            .foregroundColor(.gray)
                        
                        if let modelo = estacionamento.veiculo.modelo {
                            Text("•")
                                .foregroundColor(.gray)
                            Text(modelo)
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                    }
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 4) {
                    Text(estacionamento.tempoFormatado)
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(.blue)
                    Text("hh:mm")
                        .font(.caption2)
                        .foregroundColor(.gray)
                }
            }
            
            Divider()
            
            HStack(spacing: 10) {
                if let cor = estacionamento.veiculo.cor {
                    Label(cor, systemImage: "paintpalette.fill")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
                
                Spacer()
                
                if estacionamento.saida == nil {
                    Button(action: {
                        mostrarPagamento = true
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.right.circle.fill")
                            Text("Registrar Saída")
                        }
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 8)
                        .background(Color.green)
                        .cornerRadius(20)
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
        .padding(.horizontal)
        .sheet(isPresented: $mostrarPagamento) {
            PagamentoView(estacionamento: estacionamento)
        }
    }
}

struct HistoricoCard: View {
    let estacionamento: Estacionamento
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                ZStack {
                    Circle()
                        .fill(estacionamento.veiculo.tipo == .carro ? Color.blue.opacity(0.1) : Color.orange.opacity(0.1))
                        .frame(width: 45, height: 45)
                    
                    Image(systemName: estacionamento.veiculo.tipo == .carro ? "car.fill" : "bicycle")
                        .foregroundColor(estacionamento.veiculo.tipo == .carro ? .blue : .orange)
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    Text(estacionamento.veiculo.placa)
                        .font(.headline)
                    Text("Vaga \(estacionamento.vaga)")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 3) {
                    if let valor = estacionamento.valorTotal {
                        Text("R$ \(String(format: "%.2f", valor))")
                            .font(.headline)
                            .foregroundColor(.green)
                        if let metodo = estacionamento.metodoPagamento {
                            Text(metodo.rawValue)
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                    } else {
                        Text(estacionamento.tempoFormatado)
                            .font(.headline)
                            .foregroundColor(.blue)
                        Text("Ativo")
                            .font(.caption)
                            .foregroundColor(.blue)
                    }
                }
            }
            
            HStack(spacing: 15) {
                Label(estacionamento.entrada.formatado("dd/MM HH:mm"), systemImage: "clock.fill")
                    .font(.caption)
                    .foregroundColor(.gray)
                
                if let saida = estacionamento.saida {
                    Image(systemName: "arrow.right")
                        .font(.caption2)
                        .foregroundColor(.gray)
                    Label(saida.formatado("dd/MM HH:mm"), systemImage: "clock.fill")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
            }
        }
        .padding(.vertical, 5)
    }
}

struct PagamentoView: View {
    let estacionamento: Estacionamento
    @EnvironmentObject var parkingVM: ParkingViewModel
    @Environment(\.dismiss) var dismiss
    @State private var metodoPagamento: Estacionamento.MetodoPagamento = .pix
    
    var valorCalculado: Double {
        CalculadoraEstacionamento.calcularValor(
            tipo: estacionamento.veiculo.tipo,
            tempo: estacionamento.tempoEstacionado
        )
    }
    
    var body: some View {
        NavigationView {
            GeometryReader { geometry in
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(spacing: 20) {
                            VStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(estacionamento.veiculo.tipo == .carro ? Color.blue.opacity(0.1) : Color.orange.opacity(0.1))
                                        .frame(width: 70, height: 70)
                                    
                                    Image(systemName: estacionamento.veiculo.tipo == .carro ? "car.fill" : "bicycle")
                                        .font(.system(size: 35))
                                        .foregroundColor(estacionamento.veiculo.tipo == .carro ? .blue : .orange)
                                }
                                
                                Text(estacionamento.veiculo.placa)
                                    .font(.title2)
                                    .fontWeight(.bold)
                                
                                HStack(spacing: 10) {
                                    Label("Vaga \(estacionamento.vaga)", systemImage: "parkingsign.circle.fill")
                                        .font(.caption)
                                        .foregroundColor(.gray)
                                    
                                    if let modelo = estacionamento.veiculo.modelo {
                                        Text("•")
                                            .foregroundColor(.gray)
                                        Text(modelo)
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                    }
                                }
                            }
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color(.systemGray6))
                            .cornerRadius(12)
                            .padding(.horizontal)
                            
                            HStack {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text("Tempo")
                                        .font(.caption)
                                        .foregroundColor(.gray)
                                    Text(estacionamento.tempoFormatado)
                                        .font(.title3)
                                        .fontWeight(.bold)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 5) {
                                    Text("Valor Total")
                                        .font(.caption)
                                        .foregroundColor(.gray)
                                    Text("R$ \(String(format: "%.2f", valorCalculado))")
                                        .font(.title3)
                                        .fontWeight(.bold)
                                        .foregroundColor(.green)
                                }
                            }
                            .padding()
                            .background(Color(.systemGray6))
                            .cornerRadius(12)
                            .padding(.horizontal)
                            
                            VStack(alignment: .leading, spacing: 8) {
                                DetailRow(label: "Taxa", value: "R$ \(estacionamento.veiculo.tipo == .carro ? "5,00" : "3,00")/h")
                                Divider()
                                DetailRow(label: "Entrada", value: estacionamento.entrada.formatado("HH:mm"))
                                Divider()
                                DetailRow(label: "Saída", value: Date().formatado("HH:mm"))
                            }
                            .font(.caption)
                            .padding()
                            .background(Color(.systemGray6))
                            .cornerRadius(12)
                            .padding(.horizontal)
                            
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Método de Pagamento")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .padding(.horizontal)
                                
                                VStack(spacing: 10) {
                                    ForEach(Estacionamento.MetodoPagamento.allCases, id: \.self) { metodo in
                                        Button(action: {
                                            withAnimation(.spring(response: 0.3)) {
                                                metodoPagamento = metodo
                                            }
                                        }) {
                                            HStack(spacing: 12) {
                                                Image(systemName: iconePagamento(metodo))
                                                    .font(.title3)
                                                    .foregroundColor(metodoPagamento == metodo ? .blue : .gray)
                                                    .frame(width: 30)
                                                
                                                Text(metodo.rawValue)
                                                    .fontWeight(metodoPagamento == metodo ? .semibold : .regular)
                                                    .foregroundColor(.primary)
                                                
                                                Spacer()
                                                
                                                if metodoPagamento == metodo {
                                                    Image(systemName: "checkmark.circle.fill")
                                                        .foregroundColor(.blue)
                                                }
                                            }
                                            .padding(.horizontal, 15)
                                            .padding(.vertical, 12)
                                            .background(metodoPagamento == metodo ? Color.blue.opacity(0.1) : Color(.systemGray6))
                                            .cornerRadius(10)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 10)
                                                    .stroke(metodoPagamento == metodo ? Color.blue : Color.clear, lineWidth: 2)
                                            )
                                        }
                                        .buttonStyle(PlainButtonStyle())
                                    }
                                }
                                .padding(.horizontal)
                            }
                            
                            Color.clear.frame(height: 100)
                        }
                        .padding(.top, 10)
                        .padding(.bottom, 20)
                    }
                    
                    VStack(spacing: 0) {
                        Divider()
                        
                        Button(action: {
                            parkingVM.registrarSaida(estacionamento: estacionamento, metodoPagamento: metodoPagamento)
                            dismiss()
                        }) {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                Text("Confirmar Pagamento")
                                    .fontWeight(.bold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.green)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                        }
                        .padding(.horizontal)
                        .padding(.vertical, 12)
                        .background(Color(.systemBackground))
                    }
                }
            }
            .navigationTitle("Pagamento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancelar") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    func iconePagamento(_ metodo: Estacionamento.MetodoPagamento) -> String {
        switch metodo {
        case .pix: return "qrcode"
        case .credito: return "creditcard.fill"
        case .debito: return "creditcard"
        case .dinheiro: return "banknote.fill"
        }
    }
}

struct DetailRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label)
                .foregroundColor(.gray)
            Spacer()
            Text(value)
                .fontWeight(.medium)
        }
    }
}

struct VagaCell: View {
    let numero: Int
    let vagaId: String
    let ocupada: Bool
    
    var body: some View {
        VStack(spacing: 5) {
            Text("\(numero)")
                .font(.headline)
                .foregroundColor(ocupada ? .white : .primary)
            
            Text(vagaId)
                .font(.caption2)
                .foregroundColor(ocupada ? .white.opacity(0.8) : .gray)
        }
        .frame(width: 70, height: 70)
        .background(ocupada ? Color.red : Color.green.opacity(0.2))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(ocupada ? Color.red.opacity(0.3) : Color.green, lineWidth: 2)
        )
        .shadow(color: ocupada ? .red.opacity(0.2) : .green.opacity(0.2), radius: 5, x: 0, y: 2)
    }
}

struct NotificacaoView: View {
    let mensagem: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: mensagem.contains("✓") ? "checkmark.circle.fill" : mensagem.contains("⚠️") ? "exclamationmark.triangle.fill" : "xmark.circle.fill")
                .foregroundColor(mensagem.contains("✓") ? .green : mensagem.contains("⚠️") ? .orange : .red)
                .font(.title2)
            
            Text(mensagem)
                .font(.subheadline)
                .foregroundColor(.white)
            
            Spacer()
        }
        .padding()
        .background(Color.black.opacity(0.85))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
    }
}

struct EmptyStateView: View {
    let icone: String
    let titulo: String
    let descricao: String
    let acao: (() -> Void)?
    
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: icone)
                .font(.system(size: 60))
                .foregroundColor(.gray.opacity(0.5))
            Text(titulo)
                .font(.headline)
            Text(descricao)
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
            
            if let acao = acao {
                Button("Começar", action: acao)
                    .buttonStyle(.bordered)
                    .tint(.blue)
            }
        }
        .padding()
        .frame(maxHeight: .infinity)
    }
}

// MARK: - Custom TextField Style (Dark Mode Support)

struct ModernTextFieldStyle: TextFieldStyle {
    @Environment(\.colorScheme) var colorScheme
    
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .padding()
            .background(Color(.systemBackground))
            .foregroundColor(.primary)
            .accentColor(.blue)
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.gray.opacity(0.3), lineWidth: 1)
            )
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.3 : 0.1), radius: 5)
    }
}

// MARK: - Preview
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            ContentView()
                .preferredColorScheme(.light)
            
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}
