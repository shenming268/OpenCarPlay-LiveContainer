import UIKit
import PhotosUI
import CoreImage

/// 投屏背景壁纸：图片存放在 Documents，显示参数存放在 UserDefaults。
final class WallpaperStore {
    static let shared = WallpaperStore()
    static let didChange = Notification.Name("local.tds.carkit.wallpaper-did-change")

    enum Fill: Int, CaseIterable {
        case cover = 0, contain = 1, stretch = 2

        var title: String {
            switch self {
            case .cover: return CWL("铺满裁剪")
            case .contain: return CWL("完整显示")
            case .stretch: return CWL("拉伸铺满")
            }
        }
    }

    private let defaults = UserDefaults.standard
    private var cached: UIImage?
    private var cachedLoaded = false

    private var fileURL: URL {
        let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return directory.appendingPathComponent("wallpaper.jpg")
    }

    var fill: Fill {
        get { Fill(rawValue: defaults.integer(forKey: "wallpaperFill")) ?? .cover }
        set { defaults.set(newValue.rawValue, forKey: "wallpaperFill"); post() }
    }

    var blur: CGFloat {
        get { min(24, max(0, CGFloat(defaults.double(forKey: "wallpaperBlur")))) }
        set { defaults.set(Double(min(24, max(0, newValue))), forKey: "wallpaperBlur"); post() }
    }

    var dim: CGFloat {
        get { min(0.85, max(0, CGFloat(defaults.double(forKey: "wallpaperDim")))) }
        set { defaults.set(Double(min(0.85, max(0, newValue))), forKey: "wallpaperDim"); post() }
    }

    var image: UIImage? {
        if !cachedLoaded {
            cachedLoaded = true
            cached = UIImage(contentsOfFile: fileURL.path)
        }
        return cached
    }

    var hasImage: Bool { image != nil }

    func save(_ image: UIImage) {
        // 线性缩小到 2048 以内，避免主线程长时间阻塞和内存峰值。
        let maxEdge: CGFloat = 2048
        let longest = max(image.size.width, image.size.height)
        let scale = longest > maxEdge ? maxEdge / longest : 1
        var rendered = image
        if scale < 1 {
            let target = CGSize(width: max(1, (image.size.width * scale).rounded()),
                                height: max(1, (image.size.height * scale).rounded()))
            let format = UIGraphicsImageRendererFormat.default()
            format.scale = 1
            format.opaque = true
            rendered = UIGraphicsImageRenderer(size: target, format: format).image { _ in
                image.draw(in: CGRect(origin: .zero, size: target))
            }
        }
        if let data = rendered.jpegData(compressionQuality: 0.88) {
            try? data.write(to: fileURL, options: .atomic)
        }
        cached = rendered
        cachedLoaded = true
        post()
    }

    func clear() {
        try? FileManager.default.removeItem(at: fileURL)
        cached = nil
        cachedLoaded = true
        post()
    }

    private func post() {
        NotificationCenter.default.post(name: Self.didChange, object: nil)
    }
}

/// 盖在视频层之上、只遮住黑边区域的壁纸层。
///
/// 关键点：它从不覆盖画面本身 —— 用 even-odd 遮罩把中间「画面矩形」挖空，
/// 所以无论是否设置壁纸、画面是什么比例，都不会影响视频渲染。
final class WallpaperOverlayView: UIView {
    /// 画面宽高比（width / height），由外部在拿到显示计划后设置。
    var videoAspect: CGFloat = 16.0 / 9.0 {
        didSet { if abs(oldValue - videoAspect) > 0.0001 { setNeedsLayout() } }
    }

    private let imageView = UIImageView()
    private let dimView = UIView()
    private let maskShape = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        clipsToBounds = true

        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        dimView.backgroundColor = .black
        for child in [imageView, dimView] {
            child.isUserInteractionEnabled = false
            addSubview(child)
        }
        maskShape.fillRule = .evenOdd
        layer.mask = maskShape

        NotificationCenter.default.addObserver(self, selector: #selector(refresh),
                                               name: WallpaperStore.didChange, object: nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc func refresh() {
        let store = WallpaperStore.shared
        imageView.image = store.image
        switch store.fill {
        case .cover: imageView.contentMode = .scaleAspectFill
        case .contain: imageView.contentMode = .scaleAspectFit
        case .stretch: imageView.contentMode = .scaleToFill
        }
        dimView.alpha = store.dim
        imageView.layer.filters = nil
        isHidden = store.image == nil
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 1, bounds.height > 1 else { return }
        imageView.frame = bounds
        dimView.frame = bounds

        let picture = Self.aspectFitRect(aspect: videoAspect, in: bounds.insetBy(dx: 0.5, dy: 0.5))
        let path = UIBezierPath(rect: bounds)
        path.append(UIBezierPath(rect: picture))
        path.usesEvenOddFillRule = true
        maskShape.frame = bounds
        maskShape.path = path.cgPath

        // 模糊用一次性渲染的图，避免每帧跑 CoreImage。
        imageView.image = WallpaperStore.shared.image
        applyBlurIfNeeded()
    }

    private var lastBlurredRadius: CGFloat = -1

    private func applyBlurIfNeeded() {
        let radius = WallpaperStore.shared.blur
        guard let base = WallpaperStore.shared.image else { return }
        if abs(radius - lastBlurredRadius) < 0.01 { return }
        lastBlurredRadius = radius
        guard radius > 0.5 else { imageView.image = base; return }
        imageView.image = Self.blurred(base, radius: radius) ?? base
    }

    static func aspectFitRect(aspect: CGFloat, in bounds: CGRect) -> CGRect {
        guard aspect > 0.05, bounds.width > 0, bounds.height > 0 else { return bounds }
        let containerAspect = bounds.width / bounds.height
        if containerAspect > aspect {
            let height = bounds.width / aspect
            return CGRect(x: bounds.minX, y: bounds.midY - height / 2, width: bounds.width, height: height)
        } else {
            let width = bounds.height * aspect
            return CGRect(x: bounds.midX - width / 2, y: bounds.minY, width: width, height: bounds.height)
        }
    }

    private static func blurred(_ image: UIImage, radius: CGFloat) -> UIImage? {
        guard let cgImage = image.cgImage else { return nil }
        let input = CIImage(cgImage: cgImage)
        guard let filter = CIFilter(name: "CIGaussianBlur") else { return nil }
        filter.setValue(input.clampedToExtent(), forKey: kCIInputImageKey)
        filter.setValue(radius, forKey: kCIInputRadiusKey)
        guard let output = filter.outputImage?.cropped(to: input.extent),
              let blurred = CIContext().createCGImage(output, from: input.extent) else { return nil }
        return UIImage(cgImage: blurred, scale: 1, orientation: image.imageOrientation)
    }
}

/// 设置 › 投屏壁纸：选图、填充方式、模糊、暗化。
final class WallpaperSettingsController: UIViewController, PHPickerViewControllerDelegate {
    private let preview = WallpaperBackdropPreview()
    private let fillControl = UISegmentedControl(items: WallpaperStore.Fill.allCases.map { $0.title })
    private let blurSlider = UISlider()
    private let dimSlider = UISlider()
    private let statusLabel = UILabel()
    private let chooseButton = UIButton(type: .system)
    private let clearButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        view.backgroundColor = .clear
        navigationItem.largeTitleDisplayMode = .never
        if let bar = navigationController?.navigationBar {
            LiquidGlassTheme.configureNavigationBar(bar)
        }

        let backdrop = LiquidGlassBackdropView()
        backdrop.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(backdrop, at: 0)
        NSLayoutConstraint.activate([
            backdrop.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backdrop.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backdrop.topAnchor.constraint(equalTo: view.topAnchor),
            backdrop.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        preview.layer.cornerRadius = 18
        preview.layer.cornerCurve = .continuous
        preview.layer.borderWidth = 1.0
        preview.layer.borderColor = UIColor.white.withAlphaComponent(0.85).cgColor
        preview.clipsToBounds = true
        preview.heightAnchor.constraint(equalToConstant: 200).isActive = true

        LiquidGlassTheme.stylePrimaryButton(chooseButton, title: CWL("选择图片"))
        chooseButton.addTarget(self, action: #selector(chooseImage), for: .touchUpInside)

        var clearConfiguration = UIButton.Configuration.plain()
        clearConfiguration.title = CWL("清除")
        clearButton.configuration = clearConfiguration
        LiquidGlassTheme.styleGlassButton(clearButton, tint: LiquidGlassTheme.inkPrimary)
        clearButton.addTarget(self, action: #selector(clearImage), for: .touchUpInside)

        fillControl.selectedSegmentIndex = WallpaperStore.shared.fill.rawValue
        fillControl.addTarget(self, action: #selector(fillChanged), for: .valueChanged)

        blurSlider.minimumValue = 0
        blurSlider.maximumValue = 24
        blurSlider.value = Float(WallpaperStore.shared.blur)
        blurSlider.addTarget(self, action: #selector(sliderChanged), for: .valueChanged)

        dimSlider.minimumValue = 0
        dimSlider.maximumValue = 0.85
        dimSlider.value = Float(WallpaperStore.shared.dim)
        dimSlider.addTarget(self, action: #selector(sliderChanged), for: .valueChanged)

        statusLabel.font = .preferredFont(forTextStyle: .footnote)
        statusLabel.textColor = .secondaryLabel
        statusLabel.numberOfLines = 0

        let buttons = UIStackView(arrangedSubviews: [chooseButton, clearButton])
        buttons.axis = .horizontal
        buttons.spacing = 10
        buttons.distribution = .fillEqually

        let panelCard = UIView()
        panelCard.translatesAutoresizingMaskIntoConstraints = false
        LiquidGlassSurfaceView.attach(to: panelCard, cornerRadius: 24, intensity: .card)

        let stack = UIStackView(arrangedSubviews: [
            preview,
            buttons,
            row(CWL("填充方式"), fillControl),
            row(CWL("模糊"), blurSlider),
            row(CWL("暗化"), dimSlider),
            statusLabel
        ])
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        panelCard.addSubview(stack)
        view.addSubview(panelCard)
        NSLayoutConstraint.activate([
            panelCard.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            panelCard.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            panelCard.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),

            stack.leadingAnchor.constraint(equalTo: panelCard.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: panelCard.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: panelCard.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: panelCard.bottomAnchor, constant: -16)
        ])

        refreshUI()
    }

    private func row(_ title: String, _ control: UIView) -> UIStackView {
        let label = UILabel()
        label.text = title
        label.font = .preferredFont(forTextStyle: .body)
        label.setContentHuggingPriority(.required, for: .horizontal)
        let stack = UIStackView(arrangedSubviews: [label, control])
        stack.axis = .horizontal
        stack.spacing = 12
        stack.alignment = .center
        return stack
    }

    private func refreshUI() {
        preview.refresh()
        statusLabel.text = WallpaperStore.shared.hasImage
            ? CWL("壁纸只显示在画面四周的留白处（竖屏看横屏时就是上下两条），画面本身不受影响。")
            : CWL("还没有壁纸。选一张图后，画面四周的留白会显示它；画面本身不受影响。")
    }

    @objc private func chooseImage() {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selectionLimit = 1
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        present(picker, animated: true)
    }

    @objc private func clearImage() {
        WallpaperStore.shared.clear()
        refreshUI()
    }

    @objc private func fillChanged() {
        WallpaperStore.shared.fill = WallpaperStore.Fill(rawValue: fillControl.selectedSegmentIndex) ?? .cover
        refreshUI()
    }

    @objc private func sliderChanged() {
        WallpaperStore.shared.blur = CGFloat(blurSlider.value)
        WallpaperStore.shared.dim = CGFloat(dimSlider.value)
        refreshUI()
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard let provider = results.first?.itemProvider, provider.canLoadObject(ofClass: UIImage.self) else { return }
        provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
            guard let image = object as? UIImage else { return }
            DispatchQueue.main.async {
                WallpaperStore.shared.save(image)
                self?.refreshUI()
            }
        }
    }
}

/// 设置页里的预览：普通铺满显示，不做遮罩。
final class WallpaperBackdropPreview: UIView {
    private let imageView = UIImageView()
    private let dimView = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .secondarySystemGroupedBackground
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        dimView.backgroundColor = .black
        for child in [imageView, dimView] {
            child.isUserInteractionEnabled = false
            child.translatesAutoresizingMaskIntoConstraints = false
            addSubview(child)
            NSLayoutConstraint.activate([
                child.leadingAnchor.constraint(equalTo: leadingAnchor),
                child.trailingAnchor.constraint(equalTo: trailingAnchor),
                child.topAnchor.constraint(equalTo: topAnchor),
                child.bottomAnchor.constraint(equalTo: bottomAnchor)
            ])
        }
        NotificationCenter.default.addObserver(self, selector: #selector(refresh),
                                               name: WallpaperStore.didChange, object: nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc func refresh() {
        let store = WallpaperStore.shared
        imageView.image = store.image
        dimView.alpha = store.dim
        let placeholder = store.image == nil
        imageView.backgroundColor = placeholder ? .tertiarySystemGroupedBackground : .clear
    }
}
