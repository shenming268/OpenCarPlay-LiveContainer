import UIKit

enum LiquidGlassTheme {
    static let inkPrimary = UIColor(red: 15.0 / 255.0, green: 23.0 / 255.0, blue: 42.0 / 255.0, alpha: 1.0)
    static let inkSecondary = UIColor(red: 71.0 / 255.0, green: 85.0 / 255.0, blue: 105.0 / 255.0, alpha: 1.0)
    static let inkMuted = UIColor(red: 100.0 / 255.0, green: 116.0 / 255.0, blue: 139.0 / 255.0, alpha: 1.0)

    static let accentBlue = UIColor(red: 10.0 / 255.0, green: 122.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0)
    static let accentCyan = UIColor(red: 56.0 / 255.0, green: 189.0 / 255.0, blue: 248.0 / 255.0, alpha: 1.0)
    static let accentCoral = UIColor(red: 255.0 / 255.0, green: 69.0 / 255.0, blue: 58.0 / 255.0, alpha: 1.0)
    static let accentMint = UIColor(red: 16.0 / 255.0, green: 185.0 / 255.0, blue: 129.0 / 255.0, alpha: 1.0)
    static let accentAmber = UIColor(red: 245.0 / 255.0, green: 158.0 / 255.0, blue: 11.0 / 255.0, alpha: 1.0)

    static let glassCellFill = UIColor(white: 1.0, alpha: 0.58)
    static let glassTrayFill = UIColor(white: 1.0, alpha: 0.44)
    static let glassBorderLight = UIColor(white: 1.0, alpha: 0.86)
    static let glassShadowColor = UIColor(red: 15.0 / 255.0, green: 35.0 / 255.0, blue: 70.0 / 255.0, alpha: 1.0)

    static func configureNavigationBar(_ bar: UINavigationBar) {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterialLight)
        appearance.backgroundColor = UIColor(white: 1.0, alpha: 0.42)
        appearance.shadowColor = UIColor.white.withAlphaComponent(0.6)
        appearance.titleTextAttributes = [
            .foregroundColor: inkPrimary,
            .font: UIFont.systemFont(ofSize: 17, weight: .semibold)
        ]
        bar.standardAppearance = appearance
        bar.scrollEdgeAppearance = appearance
        bar.compactAppearance = appearance
        bar.tintColor = accentBlue
        bar.overrideUserInterfaceStyle = .light
    }

    static func stylePrimaryButton(
        _ button: UIButton,
        title: String? = nil,
        systemImage: String? = nil,
        active: Bool = false
    ) {
        var config = button.configuration ?? UIButton.Configuration.filled()
        let color = active ? accentCoral : accentBlue
        config.cornerStyle = .capsule
        config.baseBackgroundColor = color
        config.baseForegroundColor = .white
        if let title {
            config.title = title
        }
        if let systemImage {
            config.image = UIImage(systemName: systemImage)
        }
        config.imagePadding = 8
        config.contentInsets = NSDirectionalEdgeInsets(top: 13, leading: 20, bottom: 13, trailing: 20)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
            return outgoing
        }
        button.configuration = config
        button.layer.shadowColor = color.cgColor
        button.layer.shadowOpacity = 0.24
        button.layer.shadowRadius = 14
        button.layer.shadowOffset = CGSize(width: 0, height: 6)
        button.layer.masksToBounds = false
    }

    static func styleGlassButton(
        _ button: UIButton,
        tint: UIColor = accentBlue,
        cornerStyle: UIButton.Configuration.CornerStyle = .capsule
    ) {
        var config = button.configuration ?? UIButton.Configuration.plain()
        config.cornerStyle = cornerStyle
        config.baseForegroundColor = tint
        config.background.visualEffect = UIBlurEffect(style: .systemUltraThinMaterialLight)
        config.background.backgroundColor = UIColor(white: 1.0, alpha: 0.6)
        config.background.strokeColor = UIColor.white.withAlphaComponent(0.86)
        config.background.strokeWidth = 1.0
        config.imagePadding = 6
        button.configuration = config
        button.layer.shadowColor = glassShadowColor.cgColor
        button.layer.shadowOpacity = 0.06
        button.layer.shadowRadius = 10
        button.layer.shadowOffset = CGSize(width: 0, height: 4)
        button.layer.masksToBounds = false
    }
}

final class LiquidGlassBackdropView: UIView {
    private let baseGradient = CAGradientLayer()
    private let topLeftOrb = CAGradientLayer()
    private let topRightOrb = CAGradientLayer()
    private let bottomOrb = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        setupLayers()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isUserInteractionEnabled = false
        setupLayers()
    }

    private func setupLayers() {
        baseGradient.colors = [
            UIColor(red: 245.0 / 255.0, green: 250.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0).cgColor,
            UIColor(red: 235.0 / 255.0, green: 244.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0).cgColor,
            UIColor(red: 247.0 / 255.0, green: 250.0 / 255.0, blue: 253.0 / 255.0, alpha: 1.0).cgColor
        ]
        baseGradient.locations = [0.0, 0.48, 1.0]
        baseGradient.startPoint = CGPoint(x: 0.0, y: 0.0)
        baseGradient.endPoint = CGPoint(x: 1.0, y: 1.0)
        layer.addSublayer(baseGradient)

        configureOrb(
            topLeftOrb,
            color: UIColor(red: 125.0 / 255.0, green: 211.0 / 255.0, blue: 252.0 / 255.0, alpha: 0.34)
        )
        configureOrb(
            topRightOrb,
            color: UIColor(red: 147.0 / 255.0, green: 197.0 / 255.0, blue: 253.0 / 255.0, alpha: 0.30)
        )
        configureOrb(
            bottomOrb,
            color: UIColor(red: 167.0 / 255.0, green: 243.0 / 255.0, blue: 208.0 / 255.0, alpha: 0.22)
        )
    }

    private func configureOrb(_ orb: CAGradientLayer, color: UIColor) {
        orb.type = .radial
        orb.colors = [color.cgColor, color.withAlphaComponent(0.0).cgColor]
        orb.locations = [0.0, 1.0]
        orb.startPoint = CGPoint(x: 0.5, y: 0.5)
        orb.endPoint = CGPoint(x: 1.0, y: 1.0)
        layer.addSublayer(orb)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        baseGradient.frame = bounds
        let w = bounds.width
        let h = bounds.height
        let orbSize = max(w, h) * 0.72
        topLeftOrb.frame = CGRect(x: -orbSize * 0.32, y: -orbSize * 0.25, width: orbSize, height: orbSize)
        topRightOrb.frame = CGRect(x: w - orbSize * 0.62, y: h * 0.08, width: orbSize * 0.88, height: orbSize * 0.88)
        bottomOrb.frame = CGRect(x: w * 0.12, y: h - orbSize * 0.62, width: orbSize * 0.92, height: orbSize * 0.92)
    }
}

final class LiquidGlassSurfaceView: UIView {
    enum Intensity {
        case card
        case elevated
        case pill
        case tray
    }

    private let contentClipView = UIView()
    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialLight))
    private let tintOverlay = UIView()
    private let specularLayer = CAGradientLayer()
    private let rimLayer = CAShapeLayer()

    var cornerRadius: CGFloat = 22 {
        didSet {
            setNeedsLayout()
        }
    }

    var intensity: Intensity = .card {
        didSet {
            applyIntensity()
        }
    }

    init(cornerRadius: CGFloat = 22, intensity: Intensity = .card) {
        self.cornerRadius = cornerRadius
        self.intensity = intensity
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        setupViews()
        applyIntensity()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isUserInteractionEnabled = false
        setupViews()
        applyIntensity()
    }

    private func setupViews() {
        backgroundColor = .clear
        layer.masksToBounds = false

        contentClipView.translatesAutoresizingMaskIntoConstraints = false
        contentClipView.isUserInteractionEnabled = false
        contentClipView.clipsToBounds = true
        contentClipView.layer.cornerCurve = .continuous
        addSubview(contentClipView)

        blurView.translatesAutoresizingMaskIntoConstraints = false
        blurView.isUserInteractionEnabled = false
        contentClipView.addSubview(blurView)

        tintOverlay.translatesAutoresizingMaskIntoConstraints = false
        tintOverlay.isUserInteractionEnabled = false
        contentClipView.addSubview(tintOverlay)

        specularLayer.startPoint = CGPoint(x: 0.15, y: 0.0)
        specularLayer.endPoint = CGPoint(x: 0.85, y: 1.0)
        contentClipView.layer.addSublayer(specularLayer)

        rimLayer.fillColor = UIColor.clear.cgColor
        rimLayer.lineWidth = 1.0
        contentClipView.layer.addSublayer(rimLayer)

        NSLayoutConstraint.activate([
            contentClipView.leadingAnchor.constraint(equalTo: leadingAnchor),
            contentClipView.trailingAnchor.constraint(equalTo: trailingAnchor),
            contentClipView.topAnchor.constraint(equalTo: topAnchor),
            contentClipView.bottomAnchor.constraint(equalTo: bottomAnchor),

            blurView.leadingAnchor.constraint(equalTo: contentClipView.leadingAnchor),
            blurView.trailingAnchor.constraint(equalTo: contentClipView.trailingAnchor),
            blurView.topAnchor.constraint(equalTo: contentClipView.topAnchor),
            blurView.bottomAnchor.constraint(equalTo: contentClipView.bottomAnchor),

            tintOverlay.leadingAnchor.constraint(equalTo: contentClipView.leadingAnchor),
            tintOverlay.trailingAnchor.constraint(equalTo: contentClipView.trailingAnchor),
            tintOverlay.topAnchor.constraint(equalTo: contentClipView.topAnchor),
            tintOverlay.bottomAnchor.constraint(equalTo: contentClipView.bottomAnchor)
        ])
    }

    private func applyIntensity() {
        switch intensity {
        case .elevated:
            tintOverlay.backgroundColor = UIColor(white: 1.0, alpha: 0.56)
            specularLayer.colors = [
                UIColor(white: 1.0, alpha: 0.62).cgColor,
                UIColor(white: 1.0, alpha: 0.16).cgColor,
                UIColor(white: 1.0, alpha: 0.02).cgColor
            ]
            specularLayer.locations = [0.0, 0.38, 1.0]
            rimLayer.strokeColor = UIColor(white: 1.0, alpha: 0.90).cgColor
            layer.shadowColor = LiquidGlassTheme.glassShadowColor.cgColor
            layer.shadowOpacity = 0.09
            layer.shadowRadius = 22
            layer.shadowOffset = CGSize(width: 0, height: 10)
        case .card:
            tintOverlay.backgroundColor = UIColor(white: 1.0, alpha: 0.48)
            specularLayer.colors = [
                UIColor(white: 1.0, alpha: 0.52).cgColor,
                UIColor(white: 1.0, alpha: 0.12).cgColor,
                UIColor(white: 1.0, alpha: 0.0).cgColor
            ]
            specularLayer.locations = [0.0, 0.42, 1.0]
            rimLayer.strokeColor = UIColor(white: 1.0, alpha: 0.84).cgColor
            layer.shadowColor = LiquidGlassTheme.glassShadowColor.cgColor
            layer.shadowOpacity = 0.07
            layer.shadowRadius = 16
            layer.shadowOffset = CGSize(width: 0, height: 7)
        case .pill:
            tintOverlay.backgroundColor = UIColor(white: 1.0, alpha: 0.42)
            specularLayer.colors = [
                UIColor(white: 1.0, alpha: 0.48).cgColor,
                UIColor(white: 1.0, alpha: 0.08).cgColor
            ]
            specularLayer.locations = [0.0, 1.0]
            rimLayer.strokeColor = UIColor(white: 1.0, alpha: 0.82).cgColor
            layer.shadowColor = LiquidGlassTheme.glassShadowColor.cgColor
            layer.shadowOpacity = 0.04
            layer.shadowRadius = 8
            layer.shadowOffset = CGSize(width: 0, height: 3)
        case .tray:
            tintOverlay.backgroundColor = UIColor(white: 1.0, alpha: 0.34)
            specularLayer.colors = [
                UIColor(white: 1.0, alpha: 0.35).cgColor,
                UIColor(white: 1.0, alpha: 0.05).cgColor
            ]
            specularLayer.locations = [0.0, 1.0]
            rimLayer.strokeColor = UIColor(white: 1.0, alpha: 0.70).cgColor
            layer.shadowOpacity = 0.0
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        contentClipView.layer.cornerRadius = cornerRadius
        specularLayer.frame = contentClipView.bounds
        let insetBounds = contentClipView.bounds.insetBy(dx: 0.5, dy: 0.5)
        let path = UIBezierPath(roundedRect: insetBounds, cornerRadius: max(0, cornerRadius - 0.5))
        rimLayer.frame = contentClipView.bounds
        rimLayer.path = path.cgPath
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: cornerRadius).cgPath
    }

    @discardableResult
    static func attach(
        to view: UIView,
        cornerRadius: CGFloat,
        intensity: Intensity = .card
    ) -> LiquidGlassSurfaceView {
        if let existing = view.subviews.compactMap({ $0 as? LiquidGlassSurfaceView }).first {
            existing.cornerRadius = cornerRadius
            existing.intensity = intensity
            view.sendSubviewToBack(existing)
            return existing
        }
        let surface = LiquidGlassSurfaceView(cornerRadius: cornerRadius, intensity: intensity)
        surface.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = .clear
        view.clipsToBounds = false
        view.insertSubview(surface, at: 0)
        NSLayoutConstraint.activate([
            surface.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            surface.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            surface.topAnchor.constraint(equalTo: view.topAnchor),
            surface.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        return surface
    }
}
