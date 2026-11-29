import AVFoundation
import QuartzCore

/// Camera sau cho màn quét: `AVCaptureVideoDataOutput` BGRA đứng (xoay 90°), lấy mẫu trên queue riêng, phát `samples`
/// ≤ 15 lần/giây. Simulator không có camera ⇒ phát lưới của `ScanPreviewSeed` (đi hết luồng, chụp ảnh UI).
@MainActor
final class ScanCamera: ObservableObject {
    /// Màu mỗi ô theo kiểu nhận ra ở CHÍNH khung này (đèn, nhắc sáng, quét kiểm tra).
    @Published private(set) var samples: [CubeRGB] = []
    /// Hai mẫu (giữa + viền) mỗi ô — màn quét gộp cả lần quét để quyết kiểu carbon.
    @Published private(set) var cells: [ScanCellSample] = []
    /// Tam giác mặt Pyraminx tìm được trong khung hình (toạ độ 0…1 của khung quét; `nil` ⇒ chưa thấy).
    @Published private(set) var detected: [CGPoint]?
    /// Khung ô đang lấy mẫu (đổi theo bước: Pyraminx mặt đáy hiện tam giác đỉnh chĩa xuống).
    @Published private(set) var layout: ScanCellLayout

    init(kind: PuzzleKind = .cube3) {
        layout = ScanCellLayout.of(kind)
        #if targetEnvironment(simulator)
        seedFrame = ScanPreviewSeed.image(ScanProtocol.steps(for: kind)[0])
        #endif
    }

    func setLayout(_ l: ScanCellLayout) {
        guard l != layout else { return }
        layout = l
        let sink = sink
        queue.async { sink?.layout = l }
    }

    private func publish(_ c: [ScanCellSample]) {
        cells = c
        let style = ScanStyle.detect(c)
        samples = c.map(style.color)
    }
    @Published private(set) var torchOn = false
    private var device: AVCaptureDevice?
    /// Hệ số cân bằng trắng của lần khoá đầu — khoá lại (quay về màn quét, Undo) dùng đúng hệ số này để mọi mặt cùng
    /// một hệ màu. Chỉ quên khi mở khoá hẳn (quét lại từ đầu).
    private var lockedGains: AVCaptureDevice.WhiteBalanceGains?

    /// Máy có đèn pin (Simulator: không).
    var hasTorch: Bool { device?.hasTorch ?? false }

    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "scan.camera")
    private var sink: ScanCameraSink?
    private var configured = false
    #if targetEnvironment(simulator)
    private var seedTask: Task<Void, Never>?
    private var seedFrame: [CubeRGB]
    #endif

    /// Có lớp xem trước camera thật (device) hay không (Simulator: khung giả).
    var hasLivePreview: Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        return true
        #endif
    }

    func start() {
        #if targetEnvironment(simulator)
        startSeed()
        #else
        configureIfNeeded()
        let session = session
        queue.async { if !session.isRunning { session.startRunning() } }
        #endif
    }

    /// Khoá cân bằng trắng sau mặt đầu: camera tự chỉnh trắng theo từng mặt làm cùng một màu lệch nhau giữa các mặt.
    func lockWhiteBalance(_ locked: Bool) {
        if !locked { lockedGains = nil }
        applyWhiteBalance(locked)
    }

    private func applyWhiteBalance(_ locked: Bool) {
        guard let device, (try? device.lockForConfiguration()) != nil else { return }
        defer { device.unlockForConfiguration() }
        guard locked else {
            if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                device.whiteBalanceMode = .continuousAutoWhiteBalance
            }
            return
        }
        guard device.isWhiteBalanceModeSupported(.locked) else { return }
        if let g = lockedGains {
            device.setWhiteBalanceModeLocked(with: g)
        } else {
            device.whiteBalanceMode = .locked
            lockedGains = device.deviceWhiteBalanceGains
        }
    }

    /// Bật / tắt đèn pin (phòng tối).
    func setTorch(_ on: Bool) {
        guard let device, device.hasTorch, (try? device.lockForConfiguration()) != nil else { return }
        defer { device.unlockForConfiguration() }
        if on { try? device.setTorchModeOn(level: 0.6) } else { device.torchMode = .off }
        torchOn = on && device.torchMode == .on
    }

    func stop() {
        setTorch(false)
        // Rời màn (đẩy màn khác lên) ⇒ trả camera về tự chỉnh nhưng NHỚ hệ số để khoá lại khi quay về.
        applyWhiteBalance(false)
        #if targetEnvironment(simulator)
        seedTask?.cancel()
        seedTask = nil
        #else
        let session = session
        queue.async { if session.isRunning { session.stopRunning() } }
        #endif
    }

    /// Bước quét hiện tại chờ — chỉ nguồn giả trên Simulator dùng (đổi ảnh sau 0,8 s như người xoay khối).
    func expect(_ step: ScanStep) {
        setLayout(step.layout)
        #if targetEnvironment(simulator)
        expectFrame(ScanPreviewSeed.image(step))
        #endif
    }

    /// Quét kiểm tra một mặt (lưới theo thứ tự đọc của mặt).
    func expect(_ face: PuzzleFace) {
        setLayout(GuideCheckFlow.layout(face))
        #if targetEnvironment(simulator)
        expectFrame(ScanPreviewSeed.checkImage(face))
        #endif
    }

    #if targetEnvironment(simulator)
    /// Có giá trị ⇒ nguồn giả của CAMERA NÀY luôn phát đúng khung này (giữ trạng thái để chụp ảnh UI).
    private var frozenFrame: [CubeRGB]?

    func freezeSeed(_ frame: [CubeRGB]) { frozenFrame = frame }

    private func expectFrame(_ next: [CubeRGB]) {
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            self?.seedFrame = next
        }
    }
    #endif

    private func configureIfNeeded() {
        guard !configured else { return }
        configured = true
        session.beginConfiguration()
        session.sessionPreset = .hd1920x1080
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else {
            session.commitConfiguration()
            return
        }
        session.addInput(input)
        self.device = device
        let output = AVCaptureVideoDataOutput()
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.alwaysDiscardsLateVideoFrames = true
        let sink = ScanCameraSink(layout: layout) { [weak self] s, tri in
            Task { @MainActor in
                self?.detected = tri
                self?.publish(s)
            }
        }
        self.sink = sink
        output.setSampleBufferDelegate(sink, queue: queue)
        if session.canAddOutput(output) { session.addOutput(output) }
        if let c = output.connection(with: .video), c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
        session.commitConfiguration()
    }

    #if targetEnvironment(simulator)
    private func startSeed() {
        seedTask?.cancel()
        seedTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                self.publish((self.frozenFrame ?? self.seedFrame).map(ScanPreviewSeed.cell))
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
        }
    }
    #endif
}

/// Delegate trên queue camera: lấy mẫu, bỏ bớt khung để ≤ 15 lần/giây.
final class ScanCameraSink: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let onSamples: ([ScanCellSample], [CGPoint]?) -> Void
    /// Tam giác khung trước (pixel) — làm mượt, chỉ dùng trên queue camera.
    private var lastTriangle: [CGPoint]?
    /// Chỉ đọc/ghi trên queue camera.
    var layout: ScanCellLayout
    private var last: CFTimeInterval = 0

    init(layout: ScanCellLayout, onSamples: @escaping ([ScanCellSample], [CGPoint]?) -> Void) {
        self.layout = layout
        self.onSamples = onSamples
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        let now = CACurrentMediaTime()
        guard now - last >= 1.0 / 15, let pb = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        last = now
        let (cells, tri) = ScanSampler.sampleDetecting(pb, layout: layout, previous: lastTriangle)
        lastTriangle = tri
        let f = ScanSampler.frameRect(in: CGSize(width: CVPixelBufferGetWidth(pb), height: CVPixelBufferGetHeight(pb)))
        onSamples(cells, tri?.map { CGPoint(x: ($0.x - f.minX) / f.width, y: ($0.y - f.minY) / f.height) })
    }
}
