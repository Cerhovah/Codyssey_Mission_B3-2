import Foundation

@main
struct DemoTests {
    @MainActor static func main() async throws {
        let source = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let repo = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: repo.appendingPathComponent("demo"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: repo) }
        let file = repo.appendingPathComponent("demo/delivery.py")
        try FileManager.default.copyItem(at: source.appendingPathComponent("demo/delivery.py"), to: file)
        for args in [["init", "-q", "--template="], ["add", "--", "demo/delivery.py"],
                     ["-c", "user.name=Test", "-c", "user.email=test@example.invalid", "commit", "-qm", "start"]] {
            let git = Process()
            git.currentDirectoryURL = repo
            git.environment = ["GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1", "PATH": "/usr/bin:/bin"]
            git.executableURL = URL(fileURLWithPath: "/usr/bin/git")
            git.arguments = args
            try git.run()
            git.waitUntilExit()
            precondition(git.terminationStatus == 0)
        }
        let lesson = Lesson(folder: repo)
        await lesson.load()
        precondition(lesson.cleanSeen && lesson.log.contains("변경 사항이 없습니다"))
        let before = lesson.price
        lesson.price = before == "20000" ? "19000" : "20000"
        await lesson.load(save: true)
        precondition(lesson.changed && lesson.sample.changes.count == 2)
        lesson.go(.input)
        await lesson.protect()
        precondition(lesson.approved && lesson.sample.safe?.filter { $0.contains("[가림]") }.count == 2)
        lesson.go(.write)
        await lesson.write()
        precondition(lesson.issue.contains("AI_API_KEY") && lesson.original == nil && lesson.commit.isEmpty)
        lesson.temperature = 0.8
        precondition(lesson.options == Settings(temperature: 0.8, tokens: 800))
        lesson.changeLength = true
        lesson.tokens = "64"
        precondition(lesson.options == Settings(temperature: 0.2, tokens: 64))
        lesson.go(.review)
        await lesson.check()
        precondition(lesson.review?.checks?.first == "25,000원 주문 → 배송비 0원")
        precondition(lesson.attempts == 0 && lesson.review?.missing?.contains("AI_API_KEY") == true)
        await lesson.load(save: true, restore: true)
        precondition(lesson.price == before && !lesson.sample.changed && !lesson.approved)
        print("PASS  실제 파일 저장 · Git · 개인정보 가림 · 키 누락 · 옵션 분리 · 배송비 확인 · 원래대로")
    }
}
