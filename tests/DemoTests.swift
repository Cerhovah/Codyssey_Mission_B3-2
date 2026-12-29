import Foundation
import AppKit

@main
struct DemoTests {
    @MainActor static func main() async throws {
        let lab = Lab()
        await lab.setup()
        defer { lab.cleanup() }
        guard let sample = lab.practice else { throw LabError(lab.problem) }
        await lab.scan()
        precondition(lab.snapshot == nil && lab.log.contains("변경 사항이 없습니다"))
        lab.edit("100")
        await lab.scan()
        guard let snapshot = lab.snapshot else { throw LabError(lab.problem) }
        precondition(snapshot.additions == 1 && snapshot.deletions == 1 && lab.waiting)
        precondition(snapshot.lines.contains { $0.hasPrefix("+") && $0.contains("default=100,") })
        print("PASS  Git 기준 커밋 → main.py 200 → 100 → 실제 diff")
        try await Task.sleep(nanoseconds: 1_600_000_000)
        await lab.scan()
        for _ in 0..<50 where lab.a == nil { try await Task.sleep(nanoseconds: 100_000_000) }
        precondition(lab.a?.response.commit?.contains("100줄") == true)
        precondition(lab.a?.response.pr?.contains("## How to Test") == true)
        precondition(lab.attempts == 0 && !lab.waiting)
        let first = lab.a?.response.commit
        lab.settings.temperature = 0.9
        await lab.generate()
        precondition(lab.compare && lab.a?.response.commit == first && lab.b?.response.commit != first)
        lab.settings = Options(temperature: 0.2, tokens: "64")
        await lab.generate()
        precondition(lab.b?.response.error?.contains("잘렸습니다") == true)
        precondition(lab.b?.response.pr == nil && lab.snapshot == snapshot)
        print("PASS  자동 생성 · A 유지 · 온도 변경 · 절단 시 부분 출력 차단 (연습)")
        let external = sample.baseline.replacingOccurrences(of: "default=200,", with: "default=125,")
        try external.write(to: sample.file, atomically: true, encoding: .utf8)
        await lab.scan()
        precondition(lab.a == nil && lab.b == nil && !lab.compare && lab.waiting)
        lab.settings.tokens = "0"
        precondition(!lab.canRun)
        lab.edit("200")
        await lab.scan()
        precondition(lab.snapshot == nil)
        lab.switchFolder(true)
        lab.edit("100")
        precondition(!lab.automatic && lab.folder == lab.root)
        let restored = try String(contentsOf: sample.file, encoding: .utf8)
        precondition(restored == sample.baseline)
        print("PASS  외부 저장 감지 · 이전 결과 폐기 · 복원 · 원본 쓰기 방지")
    }
}
