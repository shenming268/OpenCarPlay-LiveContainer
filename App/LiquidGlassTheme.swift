import UIKit

enum LiquidGlassTheme {
    static let inkPrimary = UIColor(red: 29.0 / 255.0, green: 29.0 / 255.0, blue: 31.0 / 255.0, alpha: 1.0)
    static let inkSecondary = UIColor(red: 60.0 / 255.0, green: 60.0 / 255.0, blue: 67.0 / 255.0, alpha: 0.68)
    static let inkMuted = UIColor(red: 60.0 / 255.0, green: 60.0 / 255.0, blue: 67.0 / 255.0, alpha: 0.48)

    static let accentBlue = UIColor(red: 0.0 / 255.0, green: 122.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0)
    static let accentCoral = UIColor(red: 255.0 / 255.0, green: 59.0 / 255.0, blue: 48.0 / 255.0, alpha: 1.0)
    static let accentMint = UIColor(red: 52.0 / 255.0, green: 199.0 / 255.0, blue: 89.0 / 255.0, alpha: 1.0)
    static let accentAmber = UIColor(red: 255.0 / 255.0, green: 149.0 / 255.0, blue: 0.0 / 255.0, alpha: 1.0)

    static let glassCellFill = UIColor(white: 1.0, alpha: 0.28)
    static let glassTrayFill = UIColor(white: 1.0, alpha: 0.18)
    static let glassBorderLight = UIColor(white: 1.0, alpha: 0.72)
    static let glassShadowColor = UIColor(red: 15.0 / 255.0, green: 30.0 / 255.0, blue: 65.0 / 255.0, alpha: 1.0)

    static func configureNavigationBar(_ bar: UINavigationBar) {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterialLight)
        appearance.backgroundColor = UIColor(white: 1.0, alpha: 0.22)
        appearance.shadowColor = UIColor.white.withAlphaComponent(0.45)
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
        config.baseBackgroundColor = color.withAlphaComponent(0.86)
        config.baseForegroundColor = .white
        config.background.strokeColor = UIColor.white.withAlphaComponent(0.55)
        config.background.strokeWidth = 1.0
        if let title {
            config.title = title
        }
        if let systemImage {
            config.image = UIImage(systemName: systemImage)
        }
        config.imagePadding = 8
        config.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 22, bottom: 14, trailing: 22)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
            return outgoing
        }
        button.configuration = config
        button.layer.shadowColor = color.cgColor
        button.layer.shadowOpacity = 0.30
        button.layer.shadowRadius = 16
        button.layer.shadowOffset = CGSize(width: 0, height: 8)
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
        config.background.backgroundColor = UIColor(white: 1.0, alpha: 0.28)
        config.background.strokeColor = UIColor.white.withAlphaComponent(0.78)
        config.background.strokeWidth = 1.0
        config.imagePadding = 6
        button.configuration = config
        button.layer.shadowColor = glassShadowColor.cgColor
        button.layer.shadowOpacity = 0.06
        button.layer.shadowRadius = 10
        button.layer.shadowOffset = CGSize(width: 0, height: 4)
        button.layer.masksToBounds = false
    }

    static func makeAppIconBadge(symbol: String) -> UIView {
        AppleAppIconBadgeView(symbol: symbol)
    }
}

final class AppleAppIconBadgeView: UIView {
    private let clipView = UIView()
    private let gradientLayer = CAGradientLayer()
    private let glossLayer = CAGradientLayer()
    private let iconView = UIImageView()

    init(symbol: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.shadowColor = LiquidGlassTheme.accentBlue.cgColor
        layer.shadowOpacity = 0.28
        layer.shadowRadius = 14
        layer.shadowOffset = CGSize(width: 0, height: 6)

        clipView.translatesAutoresizingMaskIntoConstraints = false
        clipView.clipsToBounds = true
        clipView.layer.cornerRadius = 14
        clipView.layer.cornerCurve = .continuous
        clipView.layer.borderWidth = 1.0
        clipView.layer.borderColor = UIColor.white.withAlphaComponent(0.68).cgColor
        addSubview(clipView)

        gradientLayer.colors = [
            UIColor(red: 56.0 / 255.0, green: 170.0 / 255.0, blue: 255.0 / 255.0, alpha: 0.94).cgColor,
            LiquidGlassTheme.accentBlue.cgColor
        ]
        gradientLayer.startPoint = CGPoint(x: 0.15, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 0.85, y: 1.0)
        clipView.layer.addSublayer(gradientLayer)

        glossLayer.colors = [
            UIColor.white.withAlphaComponent(0.45).cgColor,
            UIColor.white.withAlphaComponent(0.0).cgColor
        ]
        glossLayer.locations = [0.0, 0.55]
        glossLayer.startPoint = CGPoint(x: 0.5, y: 0.0)
        glossLayer.endPoint = CGPoint(x: 0.5, y: 1.0)
        clipView.layer.addSublayer(glossLayer)

        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 22, weight: .semibold)
        iconView.image = UIImage(systemName: symbol, withConfiguration: symbolConfig)
        iconView.tintColor = .white
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        clipView.addSubview(iconView)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 52),
            heightAnchor.constraint(equalToConstant: 52),
            clipView.leadingAnchor.constraint(equalTo: leadingAnchor),
            clipView.trailingAnchor.constraint(equalTo: trailingAnchor),
            clipView.topAnchor.constraint(equalTo: topAnchor),
            clipView.bottomAnchor.constraint(equalTo: bottomAnchor),
            iconView.centerXAnchor.constraint(equalTo: clipView.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: clipView.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 26),
            iconView.heightAnchor.constraint(equalToConstant: 26)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = clipView.bounds
        glossLayer.frame = clipView.bounds
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: 14).cgPath
    }
}

final class LiquidGlassBackdropView: UIView {
    private let baseGradient = CAGradientLayer()
    private let topLeftOrb = CAGradientLayer()
    private let midRightOrb = CAGradientLayer()
    private let lowerLeftOrb = CAGradientLayer()
    private let bottomRightOrb = CAGradientLayer()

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
            UIColor(red: 238.0 / 255.0, green: 246.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0).cgColor,
            UIColor(red: 228.0 / 255.0, green: 239.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0).cgColor,
            UIColor(red: 243.0 / 255.0, green: 247.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0).cgColor
        ]
        baseGradient.locations = [0.0, 0.48, 1.0]
        baseGradient.startPoint = CGPoint(x: 0.0, y: 0.0)
        baseGradient.endPoint = CGPoint(x: 1.0, y: 1.0)
        layer.addSublayer(baseGradient)

        configureOrb(
            topLeftOrb,
            color: UIColor(red: 56.0 / 255.0, green: 189.0 / 255.0, blue: 248.0 / 255.0, alpha: 0.46)
        )
        configureOrb(
            midRightOrb,
            color: UIColor(red: 99.0 / 255.0, green: 102.0 / 255.0, blue: 241.0 / 255.0, alpha: 0.28)
        )
        configureOrb(
            lowerLeftOrb,
            color: UIColor(red: 244.0 / 255.0, green: 114.0 / 255.0, blue: 182.0 / 255.0, alpha: 0.20)
        )
        configureOrb(
            bottomRightOrb,
            color: UIColor(red: 52.0 / 255.0, green: 211.0 / 255.0, blue: 153.0 / 255.0, alpha: 0.28)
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
        topLeftOrb.frame = CGRect(x: -orbSize * 0.30, y: -orbSize * 0.24, width: orbSize, height: orbSize)
        midRightOrb.frame = CGRect(x: w - orbSize * 0.58, y: h * 0.12, width: orbSize * 0.88, height: orbSize * 0.88)
        lowerLeftOrb.frame = CGRect(x: -orbSize * 0.22, y: h * 0.56, width: orbSize * 0.82, height: orbSize * 0.82)
        bottomRightOrb.frame = CGRect(x: w * 0.26, y: h - orbSize * 0.56, width: orbSize * 0.88, height: orbSize * 0.88)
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
    private let rimGradientLayer = CAGradientLayer()
    private let rimMaskLayer = CAShapeLayer()

    var cornerRadius: CGFloat = 24 {
        didSet {
            setNeedsLayout()
        }
    }

    var intensity: Intensity = .card {
        didSet {
            applyIntensity()
        }
    }

    init(cornerRadius: CGFloat = 24, intensity: Intensity = .card) {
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

        specularLayer.startPoint = CGPoint(x: 0.5, y: 0.0)
        specularLayer.endPoint = CGPoint(x: 0.5, y: 1.0)
        contentClipView.layer.addSublayer(specularLayer)

        rimGradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        rimGradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        rimGradientLayer.colors = [
            UIColor(white: 1.0, alpha: 0.96).cgColor,
            UIColor(white: 1.0, alpha: 0.26).cgColor,
            UIColor(white: 1.0, alpha: 0.68).cgColor
        ]
        rimGradientLayer.locations = [0.0, 0.5, 1.0]
        rimMaskLayer.fillColor = UIColor.clear.cgColor
        rimMaskLayer.strokeColor = UIColor.white.cgColor
        rimMaskLayer.lineWidth = 1.25
        rimGradientLayer.mask = rimMaskLayer
        contentClipView.layer.addSublayer(rimGradientLayer)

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
            blurView.alpha = 0.84
            tintOverlay.backgroundColor = UIColor(white: 1.0, alpha: 0.16)
            specularLayer.colors = [
                UIColor(white: 1.0, alpha: 0.54).cgColor,
                UIColor(white: 1.0, alpha: 0.08).cgColor,
                UIColor(white: 1.0, alpha: 0.0).cgColor
            ]
            specularLayer.locations = [0.0, 0.34, 0.52]
            layer.shadowColor = LiquidGlassTheme.glassShadowColor.cgColor
            layer.shadowOpacity = 0.10
            layer.shadowRadius = 24
            layer.shadowOffset = CGSize(width: 0, height: 10)
        case .card:
            blurView.alpha = 0.80
            tintOverlay.backgroundColor = UIColor(white: 1.0, alpha: 0.13)
            specularLayer.colors = [
                UIColor(white: 1.0, alpha: 0.44).cgColor,
                UIColor(white: 1.0, alpha: 0.06).cgColor,
                UIColor(white: 1.0, alpha: 0.0).cgColor
            ]
            specularLayer.locations = [0.0, 0.32, 0.50]
            layer.shadowColor = LiquidGlassTheme.glassShadowColor.cgColor
            layer.shadowOpacity = 0.08
            layer.shadowRadius = 18
            layer.shadowOffset = CGSize(width: 0, height: 8)
        case .pill:
            blurView.alpha = 0.78
            tintOverlay.backgroundColor = UIColor(white: 1.0, alpha: 0.20)
            specularLayer.colors = [
                UIColor(white: 1.0, alpha: 0.48).cgColor,
                UIColor(white: 1.0, alpha: 0.0).cgColor
            ]
            specularLayer.locations = [0.0, 0.48]
            layer.shadowColor = LiquidGlassTheme.glassShadowColor.cgColor
            layer.shadowOpacity = 0.05
            layer.shadowRadius = 10
            layer.shadowOffset = CGSize(width: 0, height: 4)
        case .tray:
            blurView.alpha = 0.52
            tintOverlay.backgroundColor = UIColor(white: 1.0, alpha: 0.12)
            specularLayer.colors = [
                UIColor(white: 1.0, alpha: 0.24).cgColor,
                UIColor(white: 1.0, alpha: 0.0).cgColor
            ]
            specularLayer.locations = [0.0, 0.42]
            layer.shadowOpacity = 0.0
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        contentClipView.layer.cornerRadius = cornerRadius
        specularLayer.frame = contentClipView.bounds
        rimGradientLayer.frame = contentClipView.bounds
        rimMaskLayer.frame = contentClipView.bounds
        let insetBounds = contentClipView.bounds.insetBy(dx: 0.625, dy: 0.625)
        let path = UIBezierPath(roundedRect: insetBounds, cornerRadius: max(0, cornerRadius - 0.625))
        rimMaskLayer.path = path.cgPath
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
