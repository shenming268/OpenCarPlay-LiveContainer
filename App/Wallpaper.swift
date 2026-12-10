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
    private var cachedBlurRadius: CGFloat = -1
    private var cachedBlurImage: UIImage?

    private var fileURL: URL {
        let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return directory.appendingPathComponent("wallpaper.jpg")
    }

    var fill: Fill {
        get { Fill(rawValue: defaults.integer(forKey: "wallpaperFill")) ?? .cover }
        set { defaults.set(newValue.rawValue, forKey: "wallpaperFill"); post() }
    }

    var blur: CGFloat {
        get { min(30, max(0, CGFloat(defaults.double(forKey: "wallpaperBlur")))) }
        set { defaults.set(Double(min(30, max(0, newValue))), forKey: "wallpaperBlur"); post() }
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

    /// 带上模糊参数后的成品图，供背景视图直接使用。
    func displayImage() -> UIImage? {
        guard let image else { return nil }
        let radius = blur
        guard radius > 0.5 else { return image }
        if let cachedBlurImage, abs(cachedBlurRadius - radius) < 0.01 { return cachedBlurImage }
        let blurred = WallpaperStore.gaussian(image, radius: radius) ?? image
        cachedBlurImage = blurred
        cachedBlurRadius = radius
        return blurred
    }

    func save(_ image: UIImage) {
        let maxEdge: CGFloat = 2400
        let longest = max(image.size.width, image.size.height)
        let scale = longest > maxEdge ? maxEdge / longest : 1
        let rendered: UIImage
        if scale < 1 {
            let target = CGSize(width: max(1, (image.size.width * scale).rounded()),
                                height: max(1, (image.size.height * scale).rounded()))
            rendered = UIGraphicsImageRenderer(size: target).image { _ in
                image.draw(in: CGRect(origin: .zero, size: target))
            }
        } else {
            rendered = image
        }
        if let data = rendered.jpegData(compressionQuality: 0.9) {
            try? data.write(to: fileURL, options: .atomic)
        }
        cached = rendered
        cachedLoaded = true
        cachedBlurImage = nil
        cachedBlurRadius = -1
        post()
    }

    func clear() {
        try? FileManager.default.removeItem(at: fileURL)
        cached = nil
        cachedLoaded = true
        cachedBlurImage = nil
        cachedBlurRadius = -1
        post()
    }

    private func post() {
        NotificationCenter.default.post(name: Self.didChange, object: nil)
    }

    private static func gaussian(_ image: UIImage, radius: CGFloat) -> UIImage? {
        guard let cgImage = image.cgImage else { return nil }
        let input = CIImage(cgImage: cgImage)
        guard let filter = CIFilter(name: "CIGaussianBlur") else { return nil }
        filter.setValue(input.clampedToExtent(), forKey: kCIInputImageKey)
        filter.setValue(radius, forKey: kCIInputRadiusKey)
        guard let output = filter.outputImage?.cropped(to: input.extent),
              let blurred = CIContext().createCGImage(output, from: input.extent) else { return nil }
        return UIImage(cgImage: blurred, scale: image.scale, orientation: image.imageOrientation)
    }
}

/// 视频层下面的壁纸背景：铺满 + 可调暗。
final class WallpaperBackdropView: UIView {
    private let imageView = UIImageView()
    private let dimView = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true
        backgroundColor = .black
        imageView.clipsToBounds = true
        dimView.backgroundColor = .black
        for child in [imageView, dimView] {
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
        imageView.image = store.displayImage()
        switch store.fill {
        case .cover: imageView.contentMode = .scaleAspectFill
        case .contain: imageView.contentMode = .scaleAspectFit
        case .stretch: imageView.contentMode = .scaleToFill
        }
        dimView.alpha = store.dim
        isHidden = store.image == nil
    }
}

/// 设置 › 投屏壁纸：选图、填充方式、模糊、暗化。
final class WallpaperSettingsController: UIViewController, PHPickerViewControllerDelegate {
    private let preview = WallpaperBackdropView()
    private let fillControl = UISegmentedControl(items: WallpaperStore.Fill.allCases.map { $0.title })
    private let blurSlider = UISlider()
    private let dimSlider = UISlider()
    private let statusLabel = UILabel()
    private let chooseButton = UIButton(type: .system)
    private let clearButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground
        navigationItem.largeTitleDisplayMode = .never

        preview.layer.cornerRadius = 14
        preview.layer.cornerCurve = .continuous
        preview.heightAnchor.constraint(equalToConstant: 200).isActive = true

        var chooseConfiguration = UIButton.Configuration.borderedProminent()
        chooseConfiguration.title = CWL("选择图片")
        chooseButton.configuration = chooseConfiguration
        chooseButton.addTarget(self, action: #selector(chooseImage), for: .touchUpInside)

        var clearConfiguration = UIButton.Configuration.bordered()
        clearConfiguration.title = CWL("清除")
        clearButton.configuration = clearConfiguration
        clearButton.addTarget(self, action: #selector(clearImage), for: .touchUpInside)

        fillControl.selectedSegmentIndex = WallpaperStore.shared.fill.rawValue
        fillControl.addTarget(self, action: #selector(fillChanged), for: .valueChanged)

        blurSlider.minimumValue = 0
        blurSlider.maximumValue = 30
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
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20)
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
            ? CWL("壁纸已设置。它会显示在投屏画面的黑边、未出画时的底色以及浏览器接收页背景上；CarPlay 画面本身是不透明的。")
            : CWL("还没有壁纸。选一张图后，投屏画面的黑边会显示它；CarPlay 画面本身是不透明的。")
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
        preview.refresh()
    }

    @objc private func sliderChanged() {
        WallpaperStore.shared.blur = CGFloat(blurSlider.value)
        WallpaperStore.shared.dim = CGFloat(dimSlider.value)
        preview.refresh()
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
