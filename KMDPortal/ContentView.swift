import SwiftUI
import Combine

// MARK: - Static API Configuration
enum APIConfig {
    static let baseURL = "http://127.0.0.1:8000/api"
}

// MARK: - Decodable Helpers
struct FlexibleBool: Codable {
    let value: Bool
    
    init(value: Bool) {
        self.value = value
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let boolVal = try? container.decode(Bool.self) {
            self.value = boolVal
        } else if let intVal = try? container.decode(Int.self) {
            self.value = (intVal != 0)
        } else if let strVal = try? container.decode(String.self) {
            self.value = (strVal == "1" || strVal.lowercased() == "true")
        } else {
            self.value = false
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

// MARK: - Data Models
struct UserData: Codable, Identifiable {
    let id: Int
    let name: String
    let email: String
    let role_id: Int
    let role_name: String
    let status: String
    let created_at: String?
}

struct AuthData: Codable {
    let user: UserData
    let token: String
}

struct AuthResponse: Codable {
    let status: String
    let message: String?
    let data: AuthData?
}

struct AnnouncementItem: Codable, Identifiable {
    let id: Int
    let section_id: Int?
    let section_name: String?
    let title: String
    let content: String
    let banner_url: String?
    let is_pinned: FlexibleBool?
    let created_at: String?
}

struct AnnouncementsResponse: Codable {
    let status: String?
    let message: String?
    let data: AnnouncementsData?
    
    struct AnnouncementsData: Codable {
        let announcements: [AnnouncementItem]?
    }
}

struct NotificationItem: Codable, Identifiable {
    let id: Int
    let user_id: Int?
    let title: String?
    let content: String?
    let is_read: FlexibleBool?
    let created_at: String?
}

struct NotificationsResponse: Codable {
    let status: String?
    let message: String?
    let data: NotificationsData?
    
    struct NotificationsData: Codable {
        let notifications: [NotificationItem]?
        let unread_count: Int?
    }
}

struct GuardianStudentItem: Codable, Identifiable {
    let id: Int
    let user_id: Int?
    let name: String
    let student_reg_number: String?
    let email: String?
    let phone: String?
    let date_of_birth: String?
    let gender: String?
    let address: String?
    var relationship_type: String?
    var is_primary_contact: FlexibleBool?
    let enrolment_history: [EnrolmentHistoryItem]?
}

struct GuardianProfileItem: Codable, Identifiable {
    let id: Int
    let user_id: Int?
    let relationship_type: String?
    let is_primary_contact: FlexibleBool?
    let students: [GuardianStudentItem]?
    let student: GuardianStudentItem?
}

struct StudentProfileItem: Codable, Identifiable {
    let id: Int
    let user_id: Int?
    let name: String?
    let email: String?
    let student_reg_number: String?
    let date_of_birth: String?
    let gender: String?
    let phone: String?
    let address: String?
    let status: String?
    let guardians: [GuardianItem]?
    let enrolment_history: [EnrolmentHistoryItem]?
}

struct GuardianItem: Codable, Identifiable {
    let id: Int
    let name: String?
    let phone: String?
    let relationship_type: String?
    let is_primary_contact: FlexibleBool?
}

struct EnrolmentHistoryItem: Codable, Hashable {
    let section: String?
    let section_name: String?
    let section_code: String?
    let status: String?
    let enrolled_at: String?
}

struct AttendanceLogItem: Codable, Identifiable {
    let id: Int
    let subject_code: String?
    let section_code: String?
    let section_name: String?
    let lecturer_name: String?
    let date: String?
    let day_of_week: String?
    let status: String?
    let remark: String?
}

struct AttendanceResponse: Codable {
    let status: String?
    let data: AttendanceData?
    
    struct AttendanceData: Codable {
        let attendances: [AttendanceLogItem]?
    }
}

struct AcademicDocumentItem: Codable, Identifiable {
    let id: Int
    let student_id: Int?
    let title: String?
    let description: String?
    let document_type: String?
    let file_url: String?
    let is_verified: FlexibleBool?
    let created_at: String?
}

struct AcademicDocumentsResponse: Codable {
    let status: String?
    let data: AcademicDocumentsData?
    
    struct AcademicDocumentsData: Codable {
        let documents: [AcademicDocumentItem]?
    }
}

struct SubjectAttendanceSummary: Identifiable {
    var id: String { subject_name }
    let subject_name: String
    let attended: Int
    let total: Int
    var percentage: Int {
        total > 0 ? Int(round(Double(attended) / Double(total) * 100.0)) : 0
    }
}

// MARK: - API Network Service
final class APIService {
    static let shared = APIService()
    private init() {}
    
    private func createRequest(endpoint: String, method: String, token: String? = nil, body: Data? = nil) -> URLRequest? {
        guard let url = URL(string: "\(APIConfig.baseURL)\(endpoint)") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        
        if let token = token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        request.httpBody = body
        return request
    }
    
    func login(email: String, password: String) async throws -> AuthResponse {
        let payload = ["email": email, "password": password]
        let bodyData = try JSONSerialization.data(withJSONObject: payload)
        
        guard let request = createRequest(endpoint: "/login", method: "POST", body: bodyData) else {
            throw URLError(.badURL)
        }
        
        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode(AuthResponse.self, from: data)
    }
    
    func logout(token: String) async {
        guard let request = createRequest(endpoint: "/logout", method: "POST", token: token) else { return }
        _ = try? await URLSession.shared.data(for: request)
    }
    
    func fetchAnnouncements(token: String) async -> [AnnouncementItem] {
        let endpoints = ["/student/announcements", "/announcements"]
        for endpoint in endpoints {
            if let request = createRequest(endpoint: endpoint, method: "GET", token: token),
               let (data, response) = try? await URLSession.shared.data(for: request),
               let http = response as? HTTPURLResponse, http.statusCode == 200,
               let decoded = try? JSONDecoder().decode(AnnouncementsResponse.self, from: data),
               let items = decoded.data?.announcements {
                return items
            }
        }
        return []
    }
    
    func fetchNotifications(userId: Int, token: String) async -> ([NotificationItem], Int) {
        guard let request = createRequest(endpoint: "/notifications?user_id=\(userId)", method: "GET", token: token),
              let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              let decoded = try? JSONDecoder().decode(NotificationsResponse.self, from: data) else {
            return ([], 0)
        }
        
        let list = decoded.data?.notifications ?? []
        let unread = decoded.data?.unread_count ?? list.filter { !($0.is_read?.value ?? false) }.count
        return (list, unread)
    }
    
    func markNotificationsAsRead(userId: Int, token: String) async {
        let payload = ["user_id": userId]
        let bodyData = try? JSONSerialization.data(withJSONObject: payload)
        guard let request = createRequest(endpoint: "/notifications/mark-as-read", method: "POST", token: token, body: bodyData) else { return }
        _ = try? await URLSession.shared.data(for: request)
    }
    
    func fetchStudentProfile(userId: Int, token: String) async -> StudentProfileItem? {
        guard let request = createRequest(endpoint: "/students", method: "GET", token: token),
              let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            return nil
        }
        
        struct DirectStudentsResponse: Codable {
            let status: String?
            let data: StudentsData?
            struct StudentsData: Codable {
                let students: [StudentProfileItem]?
                let student: StudentProfileItem?
            }
        }
        
        if let decoded = try? JSONDecoder().decode(DirectStudentsResponse.self, from: data),
           let students = decoded.data?.students {
            return students.first(where: { $0.user_id == userId }) ?? students.first
        }
        return nil
    }
    
    func fetchStudentDetailById(studentId: Int, token: String) async -> StudentProfileItem? {
        guard let request = createRequest(endpoint: "/students/\(studentId)", method: "GET", token: token),
              let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            return nil
        }
        
        struct SingleStudentResponse: Codable {
            let status: String?
            let data: SingleStudentData?
            struct SingleStudentData: Codable {
                let student: StudentProfileItem?
            }
        }
        
        if let decoded = try? JSONDecoder().decode(SingleStudentResponse.self, from: data) {
            return decoded.data?.student
        }
        
        struct DirectSingleStudentResponse: Codable {
            let status: String?
            let data: StudentProfileItem?
        }
        
        if let decodedDirect = try? JSONDecoder().decode(DirectSingleStudentResponse.self, from: data) {
            return decodedDirect.data
        }
        
        return nil
    }
    
    func fetchAttendanceLogs(userId: Int, token: String) async -> [AttendanceLogItem] {
        guard let request = createRequest(endpoint: "/attendances?user_id=\(userId)", method: "GET", token: token),
              let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            return []
        }
        
        if let decoded = try? JSONDecoder().decode(AttendanceResponse.self, from: data),
           let logs = decoded.data?.attendances {
            return logs
        }
        
        struct DirectAttendanceResponse: Codable {
            let status: String?
            let data: [AttendanceLogItem]?
        }
        
        if let decodedDirect = try? JSONDecoder().decode(DirectAttendanceResponse.self, from: data),
           let logs = decodedDirect.data {
            return logs
        }
        
        return []
    }
    
    func fetchAcademicDocuments(userId: Int, token: String) async -> [AcademicDocumentItem] {
        guard let request = createRequest(endpoint: "/academic-documents?user_id=\(userId)", method: "GET", token: token),
              let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            return []
        }
        
        if let decoded = try? JSONDecoder().decode(AcademicDocumentsResponse.self, from: data),
           let docs = decoded.data?.documents {
            return docs
        }
        
        struct DirectDocsResponse: Codable {
            let status: String?
            let data: [AcademicDocumentItem]?
        }
        
        if let decodedDirect = try? JSONDecoder().decode(DirectDocsResponse.self, from: data),
           let docs = decodedDirect.data {
            return docs
        }
        
        return []
    }
    
    // MARK: Robust Flexible Guardian Profile Fetching
    func fetchGuardianProfile(userId: Int, token: String) async -> [GuardianStudentItem] {
        guard let request = createRequest(endpoint: "/guardians?user_id=\(userId)", method: "GET", token: token),
              let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            return []
        }
        
        guard let jsonObject = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }
        
        var guardianRowsData: Data? = nil
        
        if let dataDict = jsonObject["data"] as? [String: Any] {
            if let guardiansArr = dataDict["guardians"] {
                guardianRowsData = try? JSONSerialization.data(withJSONObject: guardiansArr)
            } else if let guardianObj = dataDict["guardian"] {
                guardianRowsData = try? JSONSerialization.data(withJSONObject: [guardianObj])
            }
        } else if let dataArr = jsonObject["data"] as? [[String: Any]] {
            guardianRowsData = try? JSONSerialization.data(withJSONObject: dataArr)
        }
        
        guard let rawData = guardianRowsData,
              let guardianRows = try? JSONDecoder().decode([GuardianProfileItem].self, from: rawData) else {
            return []
        }
        
        let filteredRows = guardianRows.filter { row in
            if let rowUserId = row.user_id {
                return rowUserId == userId
            }
            return true
        }
        let targetRows = filteredRows.isEmpty ? guardianRows : filteredRows
        
        var compiledStudents: [GuardianStudentItem] = []
        var uniqueIds = Set<Int>()
        
        for row in targetRows {
            let rowRel = row.relationship_type
            let rowPrimary = row.is_primary_contact
            
            let stuList = row.students ?? (row.student != nil ? [row.student!] : [])
            for stu in stuList {
                if !uniqueIds.contains(stu.id) {
                    uniqueIds.insert(stu.id)
                    var mergedStudent = stu
                    if mergedStudent.relationship_type == nil {
                        mergedStudent.relationship_type = rowRel
                    }
                    if mergedStudent.is_primary_contact == nil {
                        mergedStudent.is_primary_contact = rowPrimary
                    }
                    compiledStudents.append(mergedStudent)
                }
            }
        }
        
        return compiledStudents
    }
    
    func fetchAcademicDocumentsByStudent(studentId: Int, token: String) async -> [AcademicDocumentItem] {
        guard let request = createRequest(endpoint: "/academic-documents?student_id=\(studentId)&is_verified=1", method: "GET", token: token),
              let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            return []
        }
        
        if let decoded = try? JSONDecoder().decode(AcademicDocumentsResponse.self, from: data),
           let docs = decoded.data?.documents {
            return docs.filter { $0.is_verified?.value ?? false }
        }
        
        struct DirectDocsResponse: Codable {
            let status: String?
            let data: [AcademicDocumentItem]?
        }
        
        if let decodedDirect = try? JSONDecoder().decode(DirectDocsResponse.self, from: data),
           let docs = decodedDirect.data {
            return docs.filter { $0.is_verified?.value ?? false }
        }
        
        return []
    }
}

// MARK: - App State
@Observable
class AppState {
    var isAuthenticated: Bool = false
    var authToken: String? = nil
    var currentUser: UserData? = nil
    var studentProfile: StudentProfileItem? = nil
    
    var loginEmail = ""
    var loginPassword = ""
    var isLoggingIn = false
    var loginFeedback: String? = nil
    
    var unreadNotificationCount: Int = 0
    var announcements: [AnnouncementItem] = []
    var notifications: [NotificationItem] = []
    var attendanceLogs: [AttendanceLogItem] = []
    var academicDocuments: [AcademicDocumentItem] = []
    
    var attachedStudents: [GuardianStudentItem] = []
    var selectedGuardianStudent: GuardianStudentItem? = nil
    var selectedStudentDetail: StudentProfileItem? = nil
    var guardianStudentLogs: [AttendanceLogItem] = []
    var guardianStudentDocs: [AcademicDocumentItem] = []
    var guardianSelectedSectionCode: String? = nil
    var activeGuardianTab: String = "info"
    var isLoadingGuardianData: Bool = false
    
    var isLoadingData: Bool = false
    
    var isGuardian: Bool {
        guard let user = currentUser else { return false }
        return user.role_id == 3 || user.role_name.lowercased().contains("guardian")
    }
    
    func login() async {
        await MainActor.run {
            isLoggingIn = true
            loginFeedback = nil
        }
        
        do {
            let response = try await APIService.shared.login(email: loginEmail, password: loginPassword)
            
            await MainActor.run {
                if response.status == "success", let authData = response.data {
                    let user = authData.user
                    let roleName = user.role_name.lowercased()
                    if user.role_id == 2 || user.role_id == 3 || roleName.contains("student") || roleName.contains("guardian") {
                        self.authToken = authData.token
                        self.currentUser = user
                        self.isAuthenticated = true
                        self.loginPassword = ""
                        self.loginFeedback = nil
                    } else {
                        self.loginFeedback = "Access is restricted to Student and Guardian roles on iOS."
                    }
                } else {
                    self.loginFeedback = response.message ?? "Authentication failed."
                }
                self.isLoggingIn = false
            }
            
            if isAuthenticated {
                if isGuardian {
                    await fetchGuardianDashboardData()
                } else {
                    await fetchAllDashboardData()
                }
            }
        } catch {
            await MainActor.run {
                self.loginFeedback = "Unable to connect to server."
                self.isLoggingIn = false
            }
        }
    }
    
    func logout() async {
        if let token = authToken {
            await APIService.shared.logout(token: token)
        }
        
        await MainActor.run {
            self.isAuthenticated = false
            self.authToken = nil
            self.currentUser = nil
            self.studentProfile = nil
            self.loginEmail = ""
            self.loginPassword = ""
            self.announcements = []
            self.notifications = []
            self.attendanceLogs = []
            self.academicDocuments = []
            self.unreadNotificationCount = 0
            self.attachedStudents = []
            self.selectedGuardianStudent = nil
            self.selectedStudentDetail = nil
            self.guardianStudentLogs = []
            self.guardianStudentDocs = []
            self.guardianSelectedSectionCode = nil
        }
    }
    
    func fetchAllDashboardData() async {
        guard let token = authToken, let user = currentUser else { return }
        
        await MainActor.run {
            isLoadingData = true
        }
        
        let fetchedAnnouncements = await APIService.shared.fetchAnnouncements(token: token)
        let (fetchedNotifications, unread) = await APIService.shared.fetchNotifications(userId: user.id, token: token)
        let fetchedProfile = await APIService.shared.fetchStudentProfile(userId: user.id, token: token)
        let fetchedAttendance = await APIService.shared.fetchAttendanceLogs(userId: user.id, token: token)
        let fetchedDocs = await APIService.shared.fetchAcademicDocuments(userId: user.id, token: token)
        
        await MainActor.run {
            self.announcements = fetchedAnnouncements
            self.notifications = fetchedNotifications
            self.unreadNotificationCount = unread
            self.studentProfile = fetchedProfile
            self.attendanceLogs = fetchedAttendance
            self.academicDocuments = fetchedDocs
            self.isLoadingData = false
        }
    }
    
    func fetchGuardianDashboardData() async {
        guard let token = authToken, let user = currentUser else { return }
        
        await MainActor.run {
            isLoadingGuardianData = true
        }
        
        let students = await APIService.shared.fetchGuardianProfile(userId: user.id, token: token)
        
        await MainActor.run {
            self.attachedStudents = students
            self.isLoadingGuardianData = false
        }
    }
    
    func selectStudentForGuardian(student: GuardianStudentItem) async {
        guard let token = authToken else { return }
        
        await MainActor.run {
            self.selectedGuardianStudent = student
            self.isLoadingGuardianData = true
            self.activeGuardianTab = "info"
            self.guardianSelectedSectionCode = nil
        }
        
        let details = await APIService.shared.fetchStudentDetailById(studentId: student.id, token: token)
        
        let resolvedUserId = details?.user_id ?? student.user_id ?? student.id
        
        async let logsTask = APIService.shared.fetchAttendanceLogs(userId: resolvedUserId, token: token)
        async let docsTask = APIService.shared.fetchAcademicDocumentsByStudent(studentId: student.id, token: token)
        
        let logs = await logsTask
        let docs = await docsTask
        
        await MainActor.run {
            self.selectedStudentDetail = details
            self.guardianStudentLogs = logs.sorted { ($0.date ?? "") > ($1.date ?? "") }
            self.guardianStudentDocs = docs
            self.isLoadingGuardianData = false
        }
    }
    
    func clearSelectedGuardianStudent() {
        self.selectedGuardianStudent = nil
        self.selectedStudentDetail = nil
        self.guardianStudentLogs = []
        self.guardianStudentDocs = []
        self.guardianSelectedSectionCode = nil
    }
    
    func markNotificationsAsRead() async {
        guard let token = authToken, let user = currentUser else { return }
        await APIService.shared.markNotificationsAsRead(userId: user.id, token: token)
        await MainActor.run {
            self.unreadNotificationCount = 0
            self.notifications = self.notifications.map { item in
                NotificationItem(
                    id: item.id,
                    user_id: item.user_id,
                    title: item.title,
                    content: item.content,
                    is_read: FlexibleBool(value: true),
                    created_at: item.created_at
                )
            }
        }
    }
}

// MARK: - Root View
struct ContentView: View {
    @State private var appState = AppState()
    
    var body: some View {
        Group {
            if appState.isAuthenticated {
                if appState.isGuardian {
                    GuardianDashboardView()
                        .environment(appState)
                } else {
                    StudentDashboardView()
                        .environment(appState)
                }
            } else {
                LoginView()
                    .environment(appState)
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Login View
struct LoginView: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.02, green: 0.04, blue: 0.10).ignoresSafeArea()
                
                VStack(spacing: 24) {
                    Spacer()
                    
                    VStack(spacing: 8) {
                        Text("KMD Portal")
                            .font(.title)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                        Text("Sign in to access portal services")
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }
                    
                    if let feedback = appState.loginFeedback {
                        Text(feedback)
                            .font(.footnote)
                            .foregroundColor(.red)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(10)
                    }
                    
                    VStack(spacing: 16) {
                        TextField("Email", text: Bindable(appState).loginEmail)
                            .textFieldStyle(PlainTextFieldStyle())
                            .padding()
                            .background(Color.white.opacity(0.05))
                            .cornerRadius(10)
                            .autocapitalization(.none)
                            .keyboardType(.emailAddress)
                        
                        SecureField("Password", text: Bindable(appState).loginPassword)
                            .textFieldStyle(PlainTextFieldStyle())
                            .padding()
                            .background(Color.white.opacity(0.05))
                            .cornerRadius(10)
                    }
                    
                    Button(action: { Task { await appState.login() } }) {
                        HStack {
                            if appState.isLoggingIn {
                                ProgressView().tint(.white)
                            } else {
                                Text("Sign In").fontWeight(.semibold)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                    }
                    .disabled(appState.isLoggingIn || appState.loginEmail.isEmpty || appState.loginPassword.isEmpty)
                    
                    Spacer()
                }
                .padding(24)
            }
        }
    }
}

// MARK: - Student Dashboard View
struct StudentDashboardView: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        TabView {
            AnnouncementsView()
                .tabItem { Label("Announcements", systemImage: "megaphone") }
            
            ProfileView()
                .tabItem { Label("Profile", systemImage: "person.text.rectangle") }
            
            AttendanceView()
                .tabItem { Label("Attendance", systemImage: "checkmark.seal") }
            
            AcademicDocumentsView()
                .tabItem { Label("Documents", systemImage: "doc.text") }
            
            NotificationsView()
                .tabItem { Label("Notifications", systemImage: "bell") }
                .badge(appState.unreadNotificationCount > 0 ? appState.unreadNotificationCount : 0)
        }
        .tint(.blue)
        .refreshable {
            await appState.fetchAllDashboardData()
        }
    }
}

// MARK: - Guardian Dashboard View
struct GuardianDashboardView: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.02, green: 0.04, blue: 0.10).ignoresSafeArea()
                
                if appState.selectedGuardianStudent == nil {
                    GuardianAttachedStudentsList()
                } else {
                    GuardianStudentDetailView()
                }
            }
            .navigationTitle(appState.selectedGuardianStudent == nil ? "Attached Students" : "Student Details")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if appState.selectedGuardianStudent != nil {
                        Button(action: { appState.clearSelectedGuardianStudent() }) {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.left")
                                Text("Back")
                            }
                            .foregroundColor(.blue)
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HeaderProfileMenuContent()
                }
            }
        }
        .refreshable {
            if appState.selectedGuardianStudent == nil {
                await appState.fetchGuardianDashboardData()
            } else if let student = appState.selectedGuardianStudent {
                await appState.selectStudentForGuardian(student: student)
            }
        }
    }
}

struct GuardianAttachedStudentsList: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if appState.isLoadingGuardianData && appState.attachedStudents.isEmpty {
                    ProgressView("Loading students...").tint(.white).frame(maxWidth: .infinity, alignment: .center).padding(.top, 40)
                } else if appState.attachedStudents.isEmpty {
                    ContentUnavailableView("No Attached Students", systemImage: "person.2.slash", description: Text("No students attached to this guardian account."))
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(appState.attachedStudents) { student in
                            Button(action: {
                                Task { await appState.selectStudentForGuardian(student: student) }
                            }) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack {
                                            Text(student.name)
                                                .font(.headline)
                                                .foregroundColor(.white)
                                            if student.is_primary_contact?.value ?? false {
                                                Text("Primary")
                                                    .font(.caption2)
                                                    .fontWeight(.bold)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(Color.indigo.opacity(0.2))
                                                    .foregroundColor(.indigo)
                                                    .cornerRadius(4)
                                            }
                                        }
                                        Text(student.student_reg_number ?? "N/A")
                                            .font(.caption)
                                            .fontDesign(.monospaced)
                                            .foregroundColor(.gray)
                                        if let rel = student.relationship_type {
                                            Text(rel)
                                                .font(.caption2)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Color.white.opacity(0.08))
                                                .foregroundColor(.gray)
                                                .cornerRadius(6)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .foregroundColor(.gray)
                                }
                                .padding()
                                .background(Color.white.opacity(0.04))
                                .cornerRadius(12)
                            }
                        }
                    }
                }
            }
            .padding()
        }
    }
}

struct GuardianStudentDetailView: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        VStack(spacing: 0) {
            Picker("Tab", selection: Bindable(appState).activeGuardianTab) {
                Text("Info").tag("info")
                Text("Enrolment").tag("enrolments")
                Text("Attendance").tag("attendance")
                Text("Documents").tag("documents")
            }
            .pickerStyle(.segmented)
            .padding()
            
            ScrollView {
                VStack(spacing: 16) {
                    if appState.isLoadingGuardianData {
                        ProgressView("Loading student details...").tint(.white).padding(.top, 40)
                    } else {
                        switch appState.activeGuardianTab {
                        case "info":
                            GuardianStudentInfoTab()
                        case "enrolments":
                            GuardianStudentEnrolmentsTab()
                        case "attendance":
                            GuardianStudentAttendanceTab()
                        case "documents":
                            GuardianStudentDocumentsTab()
                        default:
                            EmptyView()
                        }
                    }
                }
                .padding()
            }
        }
    }
}

struct GuardianStudentInfoTab: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        let student = appState.selectedStudentDetail
        let summary = appState.selectedGuardianStudent
        
        VStack(alignment: .leading, spacing: 12) {
            Text("Personal Info").font(.headline).foregroundColor(.blue)
            DetailRow(title: "Name", value: student?.name ?? summary?.name ?? "N/A")
            DetailRow(title: "Reg Number", value: student?.student_reg_number ?? summary?.student_reg_number ?? "N/A")
            DetailRow(title: "Email", value: student?.email ?? summary?.email ?? "N/A")
            DetailRow(title: "Phone", value: student?.phone ?? summary?.phone ?? "N/A")
            DetailRow(title: "D.O.B", value: student?.date_of_birth ?? summary?.date_of_birth ?? "N/A")
            DetailRow(title: "Gender", value: (student?.gender ?? summary?.gender)?.capitalized ?? "N/A")
            DetailRow(title: "Address", value: student?.address ?? summary?.address ?? "N/A")
        }
        .padding()
        .background(Color.white.opacity(0.04))
        .cornerRadius(12)
    }
}

struct GuardianStudentEnrolmentsTab: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        let history = appState.selectedStudentDetail?.enrolment_history ?? appState.selectedGuardianStudent?.enrolment_history ?? []
        
        VStack(alignment: .leading, spacing: 12) {
            Text("Enrolment History").font(.headline).foregroundColor(.blue)
            if history.isEmpty {
                Text("No enrolment history available.").font(.subheadline).foregroundColor(.gray).padding(.vertical, 12)
            } else {
                ForEach(history, id: \.self) { item in
                    Button(action: {
                        let sec = item.section_code ?? item.section ?? item.section_name
                        appState.guardianSelectedSectionCode = sec
                        appState.activeGuardianTab = "attendance"
                    }) {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(item.section ?? item.section_name ?? "Section")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.white)
                                if let date = item.enrolled_at {
                                    Text(date).font(.caption2).foregroundColor(.gray)
                                }
                            }
                            Spacer()
                            Text(item.status?.capitalized ?? "Active")
                                .font(.caption2)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.green.opacity(0.2))
                                .foregroundColor(.green)
                                .cornerRadius(6)
                        }
                    }
                    Divider().background(Color.white.opacity(0.1))
                }
            }
        }
        .padding()
        .background(Color.white.opacity(0.04))
        .cornerRadius(12)
    }
}

struct GuardianStudentAttendanceTab: View {
    @Environment(AppState.self) private var appState
    
    var availableSections: [String] {
        let set = Set(appState.guardianStudentLogs.compactMap { $0.section_code })
        return Array(set).sorted()
    }
    
    var filteredLogs: [AttendanceLogItem] {
        if let sec = appState.guardianSelectedSectionCode {
            return appState.guardianStudentLogs.filter { $0.section_code == sec || $0.section_name == sec }
        }
        return appState.guardianStudentLogs
    }
    
    var overallPercentage: Int {
        let logs = filteredLogs
        guard !logs.isEmpty else { return 0 }
        let attended = logs.filter { ["present", "excused"].contains($0.status?.lowercased() ?? "") }.count
        return Int(round(Double(attended) / Double(logs.count) * 100.0))
    }
    
    var subjectSummaries: [SubjectAttendanceSummary] {
        var map: [String: (attended: Int, total: Int)] = [:]
        for log in filteredLogs {
            let sub = log.subject_code ?? "Unknown"
            var cur = map[sub] ?? (0, 0)
            cur.total += 1
            if ["present", "excused"].contains(log.status?.lowercased() ?? "") {
                cur.attended += 1
            }
            map[sub] = cur
        }
        return map.map { (k, v) in
            SubjectAttendanceSummary(subject_name: k, attended: v.attended, total: v.total)
        }.sorted { $0.percentage > $1.percentage }
    }
    
    var body: some View {
        VStack(spacing: 16) {
            if !availableSections.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        Button(action: { appState.guardianSelectedSectionCode = nil }) {
                            Text("All Sections")
                                .font(.caption)
                                .fontWeight(.semibold)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(appState.guardianSelectedSectionCode == nil ? Color.blue : Color.white.opacity(0.05))
                                .foregroundColor(.white)
                                .cornerRadius(8)
                        }
                        ForEach(availableSections, id: \.self) { sec in
                            Button(action: { appState.guardianSelectedSectionCode = sec }) {
                                Text("Section \(sec)")
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(appState.guardianSelectedSectionCode == sec ? Color.blue : Color.white.opacity(0.05))
                                    .foregroundColor(.white)
                                    .cornerRadius(8)
                            }
                        }
                    }
                }
            }
            
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Attendance Rate")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                    Spacer()
                    Text("\(overallPercentage)%")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(.blue)
                }
                
                ProgressView(value: Double(overallPercentage), total: 100)
                    .tint(.blue)
                
                let attended = filteredLogs.filter { ["present", "excused"].contains($0.status?.lowercased() ?? "") }.count
                Text("\(attended) of \(filteredLogs.count) classes attended")
                    .font(.caption2)
                    .foregroundColor(.gray)
            }
            .padding()
            .background(Color.white.opacity(0.04))
            .cornerRadius(12)
            
            VStack(alignment: .leading, spacing: 12) {
                Text("Subject-wise Attendance").font(.headline).foregroundColor(.blue)
                if subjectSummaries.isEmpty {
                    Text("No subject records found.").font(.subheadline).foregroundColor(.gray)
                } else {
                    ForEach(subjectSummaries) { sub in
                        HStack {
                            Text(sub.subject_name).font(.subheadline).foregroundColor(.white)
                            Spacer()
                            Text("\(sub.attended) / \(sub.total)").font(.caption).foregroundColor(.gray)
                            Text("\(sub.percentage)%").font(.subheadline).fontWeight(.bold).foregroundColor(.blue).frame(width: 45, alignment: .trailing)
                        }
                        Divider().background(Color.white.opacity(0.08))
                    }
                }
            }
            .padding()
            .background(Color.white.opacity(0.04))
            .cornerRadius(12)
            
            VStack(alignment: .leading, spacing: 12) {
                Text("Attendance History").font(.headline).foregroundColor(.blue)
                if filteredLogs.isEmpty {
                    Text("No attendance records found.").font(.subheadline).foregroundColor(.gray)
                } else {
                    ForEach(filteredLogs) { log in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(log.subject_code ?? "Class").font(.subheadline).fontWeight(.semibold).foregroundColor(.white)
                                Text(log.date ?? "").font(.caption2).foregroundColor(.gray)
                            }
                            Spacer()
                            Text(log.status?.uppercased() ?? "RECORDED")
                                .font(.caption2)
                                .fontWeight(.bold)
                                .padding(6)
                                .background(Color.blue.opacity(0.2))
                                .foregroundColor(.blue)
                                .cornerRadius(6)
                        }
                        Divider().background(Color.white.opacity(0.08))
                    }
                }
            }
            .padding()
            .background(Color.white.opacity(0.04))
            .cornerRadius(12)
        }
    }
}

struct GuardianStudentDocumentsTab: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Academic Documents").font(.headline).foregroundColor(.blue)
            if appState.guardianStudentDocs.isEmpty {
                Text("No verified academic documents available.").font(.subheadline).foregroundColor(.gray).padding(.vertical, 8)
            } else {
                ForEach(appState.guardianStudentDocs) { doc in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(doc.title ?? "Document").font(.subheadline).fontWeight(.semibold).foregroundColor(.white)
                            if let desc = doc.description {
                                Text(desc).font(.caption2).foregroundColor(.gray)
                            }
                        }
                        Spacer()
                        if let link = doc.file_url, let url = URL(string: link) {
                            Link(destination: url) {
                                Image(systemName: "arrow.down.circle.fill").font(.title2).foregroundColor(.blue)
                            }
                        }
                    }
                    Divider().background(Color.white.opacity(0.08))
                }
            }
        }
        .padding()
        .background(Color.white.opacity(0.04))
        .cornerRadius(12)
    }
}

// MARK: - Announcements View
struct AnnouncementsView: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.02, green: 0.04, blue: 0.10).ignoresSafeArea()
                
                if appState.isLoadingData && appState.announcements.isEmpty {
                    ProgressView("Loading...").tint(.white)
                } else if appState.announcements.isEmpty {
                    ContentUnavailableView("No Announcements", systemImage: "megaphone", description: Text("No current announcements found."))
                } else {
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ForEach(appState.announcements) { post in
                                AnnouncementCard(post: post)
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("Announcements")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { HeaderProfileMenuContent() } }
        }
    }
}

struct AnnouncementCard: View {
    let post: AnnouncementItem
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let banner = post.banner_url, let url = URL(string: banner) {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().aspectRatio(contentMode: .fill).frame(maxHeight: 160).clipped().cornerRadius(10)
                    }
                }
            }
            
            HStack {
                Text(post.section_name ?? "Global")
                    .font(.caption2)
                    .fontWeight(.bold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.blue.opacity(0.2))
                    .foregroundColor(.blue)
                    .cornerRadius(6)
                
                Spacer()
                
                if post.is_pinned?.value ?? false {
                    Label("Pinned", systemImage: "pin.fill")
                        .font(.caption2)
                        .foregroundColor(.yellow)
                }
            }
            
            Text(post.title)
                .font(.headline)
                .foregroundColor(.white)
            
            Text(post.content)
                .font(.subheadline)
                .foregroundColor(.gray)
            
            if let created = post.created_at {
                Text(created)
                    .font(.caption2)
                    .foregroundColor(.gray)
            }
        }
        .padding()
        .background(Color.white.opacity(0.04))
        .cornerRadius(12)
    }
}

// MARK: - Profile View
struct ProfileView: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.02, green: 0.04, blue: 0.10).ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 16) {
                        if let user = appState.currentUser {
                            VStack(spacing: 6) {
                                Image(systemName: "person.crop.circle.fill")
                                    .font(.system(size: 60))
                                    .foregroundColor(.blue)
                                Text(user.name)
                                    .font(.title2)
                                    .fontWeight(.bold)
                                Text(user.email)
                                    .font(.subheadline)
                                    .foregroundColor(.gray)
                            }
                            .padding()
                        }
                        
                        if let profile = appState.studentProfile {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Student Details").font(.headline).foregroundColor(.blue)
                                DetailRow(title: "Reg Number", value: profile.student_reg_number ?? "N/A")
                                DetailRow(title: "Gender", value: profile.gender ?? "N/A")
                                DetailRow(title: "Phone", value: profile.phone ?? "N/A")
                                DetailRow(title: "Status", value: profile.status?.capitalized ?? "N/A")
                            }
                            .padding()
                            .background(Color.white.opacity(0.04))
                            .cornerRadius(12)
                            
                            if let history = profile.enrolment_history, !history.isEmpty {
                                VStack(alignment: .leading, spacing: 12) {
                                    Text("Enrolment History").font(.headline).foregroundColor(.blue)
                                    ForEach(history, id: \.self) { item in
                                        HStack {
                                            VStack(alignment: .leading) {
                                                Text(item.section ?? item.section_name ?? "Section")
                                                    .font(.subheadline)
                                                    .fontWeight(.semibold)
                                                if let date = item.enrolled_at {
                                                    Text(date).font(.caption2).foregroundColor(.gray)
                                                }
                                            }
                                            Spacer()
                                            Text(item.status?.capitalized ?? "Active")
                                                .font(.caption2)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Color.green.opacity(0.2))
                                                .foregroundColor(.green)
                                                .cornerRadius(6)
                                        }
                                        Divider().background(Color.white.opacity(0.1))
                                    }
                                }
                                .padding()
                                .background(Color.white.opacity(0.04))
                                .cornerRadius(12)
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("My Profile")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { HeaderProfileMenuContent() } }
        }
    }
}

struct DetailRow: View {
    let title: String
    let value: String
    
    var body: some View {
        HStack {
            Text(title).foregroundColor(.gray).font(.subheadline)
            Spacer()
            Text(value).foregroundColor(.white).font(.subheadline).fontWeight(.medium)
        }
    }
}

// MARK: - Attendance View
struct AttendanceView: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.02, green: 0.04, blue: 0.10).ignoresSafeArea()
                
                if appState.attendanceLogs.isEmpty {
                    ContentUnavailableView("No Attendance Logs", systemImage: "calendar.badge.exclamationmark", description: Text("No attendance records found."))
                } else {
                    List(appState.attendanceLogs) { log in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(log.subject_code ?? "Class Session").font(.headline)
                                Text(log.date ?? "").font(.caption).foregroundColor(.gray)
                            }
                            Spacer()
                            Text(log.status?.uppercased() ?? "RECORDED")
                                .font(.caption2)
                                .fontWeight(.bold)
                                .padding(6)
                                .background(Color.blue.opacity(0.2))
                                .foregroundColor(.blue)
                                .cornerRadius(6)
                        }
                        .listRowBackground(Color.white.opacity(0.04))
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("Attendance")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { HeaderProfileMenuContent() } }
        }
    }
}

// MARK: - Academic Documents View
struct AcademicDocumentsView: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.02, green: 0.04, blue: 0.10).ignoresSafeArea()
                
                if appState.academicDocuments.isEmpty {
                    ContentUnavailableView("No Documents", systemImage: "doc.text", description: Text("No academic documents available."))
                } else {
                    List(appState.academicDocuments) { doc in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(doc.title ?? "Document").font(.subheadline).fontWeight(.semibold)
                                Text(doc.document_type ?? "File").font(.caption2).foregroundColor(.gray)
                            }
                            Spacer()
                            if let link = doc.file_url, let url = URL(string: link) {
                                Link(destination: url) {
                                    Image(systemName: "arrow.down.circle.fill").font(.title2).foregroundColor(.blue)
                                }
                            }
                        }
                        .listRowBackground(Color.white.opacity(0.04))
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("Documents")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { HeaderProfileMenuContent() } }
        }
    }
}

// MARK: - Notifications View
struct NotificationsView: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.02, green: 0.04, blue: 0.10).ignoresSafeArea()
                
                if appState.notifications.isEmpty {
                    ContentUnavailableView("No Notifications", systemImage: "bell.slash", description: Text("You have no notifications."))
                } else {
                    List(appState.notifications) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(item.title ?? "Notification").font(.subheadline).fontWeight(.bold)
                                Spacer()
                                if !(item.is_read?.value ?? false) {
                                    Circle().fill(Color.blue).frame(width: 8, height: 8)
                                }
                            }
                            if let content = item.content {
                                Text(content).font(.footnote).foregroundColor(.gray)
                            }
                        }
                        .listRowBackground(item.is_read?.value ?? false ? Color.white.opacity(0.02) : Color.blue.opacity(0.08))
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("Notifications")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { HeaderProfileMenuContent() } }
            .onAppear {
                Task { await appState.markNotificationsAsRead() }
            }
        }
    }
}

// MARK: - Header Profile Menu Content
struct HeaderProfileMenuContent: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        Menu {
            if let user = appState.currentUser {
                Section("\(user.name) (\(user.role_name))") {
                    Text(user.email)
                }
            }
            Button(role: .destructive) {
                Task { await appState.logout() }
            } label: {
                Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
            }
        } label: {
            Image(systemName: "person.circle.fill")
                .font(.title3)
                .foregroundColor(.white)
        }
    }
}
