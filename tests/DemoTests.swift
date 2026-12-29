import Foundation

@main
struct DemoTests {
    @MainActor static func main() async throws {
        let lab = Lab()
        await lab.setup()
        defer { lab.cleanup() }
        guard let sample = lab.practice else { throw LabError(lab.problem) }
        await lab.scan()
        precondition(!lab.presenting && !lab.live && lab.snapshot == nil && lab.log.contains("변경 사항이 없습니다"))
        lab.edit("100")
        await lab.scan()
        guard let snapshot = lab.snapshot else { throw LabError(lab.problem) }
        precondition(snapshot.additions == 1 && snapshot.deletions == 1 && snapshot.newLimit == 100)
        await lab.generate()
        precondition(!lab.waiting && lab.a == nil && lab.problem.contains("키") && lab.attempts == 0)
        print("PASS  한 줄 수정 · 200 → 100 · 키 없이 생성 차단")

        lab.showTour()
        precondition(lab.presenting && DemoStep.allCases.count == 11)
        let checks: [(DemoStep, [String])] = [
            (.clean, ["변경 사항이 없습니다", "API 요청 시도 0회"]),
            (.edit, ["default=200,", "default=100,"]),
            (.status, [" M main.py"]),
            (.diff, ["마스킹 2건", "API 요청 시도 0회"]),
            (.missing, ["AI_API_KEY", "API 요청 시도 0회"]),
            (.rules, ["test_commit_lengths", "test_pr_lengths", "OK"]),
            (.review, ["--max-lines", "100"])
        ]
        for (step, required) in checks {
            await lab.tourStep(step)
            guard let result = lab.tourResults[step], result.success, required.allSatisfy(result.text.contains)
            else { throw LabError(step.info.name + "\n" + (lab.tourResults[step]?.text ?? "")) }
        }
        precondition(lab.maskedReason == "[가림] [가림]")
        guard let tour = lab.tourPractice else { throw LabError("시연 사본 없음") }
        precondition(tour.folder != sample.folder && lab.snapshot == snapshot)
        let errors = try await Task.detached { try DemoStep.missing.run(in: tour, checkErrors: true) }.value
        precondition(errors.success && errors.text.contains("test_http_errors") && errors.text.contains("test_network_errors"))
        for step in [DemoStep.commit, .pr, .temperature, .tokens] {
            precondition(step.paid)
            let result = try await Task.detached { try step.run(in: tour) }.value
            precondition(!result.success && !result.attempted && result.text.contains("AI_API_KEY"))
        }
        precondition(DemoStep.temperature.args == DemoStep.pr.args.map { $0 == "0.2" ? "0.9" : $0 })
        precondition(DemoStep.tokens.args == DemoStep.pr.args.map { $0 == "800" ? "250" : $0 })
        await lab.tourStep(.temperature)
        precondition(lab.tourResults[.temperature]?.text.contains("07") == true)
        precondition(lab.attempts == 0)
        lab.presenting = false
        print("PASS  11단계 · 비교 기준과 옵션 · 외부 전송 0회")
        let external = sample.baseline.replacingOccurrences(of: "default=200,", with: "default=125,")
        try external.write(to: sample.file, atomically: true, encoding: .utf8)
        await lab.scan()
        precondition(lab.snapshot?.newLimit == 125 && !lab.waiting)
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
        print("PASS  외부 저장 감지 · 복원 · 원본 쓰기 방지")
    }
}
