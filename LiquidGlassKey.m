#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

// =========================================================================
// THAY ĐƯỜNG LINK TỚI FILE api.php TRÊN HOSTING CỦA BẠN VÀO DÒNG DƯỚI ĐÂY:
// =========================================================================
static NSString * const kApiEndpoint     = @"https://ten-mien-cua-ban.com/api/api.php";
static NSString * const kDefaultBuyURL   = @"https://t.me/link_cua_ban";
static NSString * const kSavedKeyStorage = @"LiquidGlass_SavedLicenseKey_v2";
static NSTimeInterval const kLaunchDelay = 1.5;

@interface LiquidGlassKeyView : UIView <UITextFieldDelegate>
@property (nonatomic, strong) UIView *cardContainer;
@property (nonatomic, strong) UITextField *keyField;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIButton *activateButton;
@property (nonatomic, copy) NSString *actionURL;
@property (nonatomic, assign) BOOL isUnlockedMode;
@end

@implementation LiquidGlassKeyView

+ (void)startVerification {
    NSString *savedKey = [[NSUserDefaults standardUserDefaults] stringForKey:kSavedKeyStorage];
    if (savedKey.length > 0) {
        [self verifyKey:savedKey completion:^(BOOL valid, NSDictionary *res) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (valid) {
                    [self presentUnlockedAlertWithData:res];
                } else {
                    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kSavedKeyStorage];
                    [[NSUserDefaults standardUserDefaults] synchronize];
                    [self presentKeyLockWithError:res[@"error"] buyURL:res[@"buy_url"]];
                }
            });
        }];
    } else {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self presentKeyLockWithError:nil buyURL:kDefaultBuyURL];
        });
    }
}

+ (NSString *)deviceIdentifier {
    NSString *idfv = [[[UIDevice currentDevice] identifierForVendor] UUIDString];
    return idfv ?: @"unknown-device";
}

+ (void)verifyKey:(NSString *)key completion:(void (^)(BOOL valid, NSDictionary *res))completion {
    NSString *encodedKey = [key stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]];
    NSString *deviceId = [self deviceIdentifier];
    NSString *urlStr = [NSString stringWithFormat:@"%@?key=%@&device_id=%@", kApiEndpoint, encodedKey, deviceId];
    NSURL *url = [NSURL URLWithString:urlStr];
    if (!url) {
        if (completion) completion(NO, @{@"error": @"URL API không hợp lệ!"});
        return;
    }

    NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    cfg.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
    NSURLSession *session = [NSURLSession sessionWithConfiguration:cfg];

    [[session dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        if (error || !data) {
            if (completion) completion(NO, @{@"error": @"Không thể kết nối máy chủ kiểm tra Key!"});
            return;
        }
        NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if (![json isKindOfClass:[NSDictionary class]]) {
            if (completion) completion(NO, @{@"error": @"Phản hồi máy chủ không hợp lệ!"});
            return;
        }
        BOOL valid = [json[@"valid"] boolValue];
        if (completion) completion(valid, json);
    }] resume];
}

+ (UIWindow *)findKeyWindow {
    if (@available(iOS 13.0, *)) {
        for (UIWindowScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (scene.activationState == UISceneActivationStateForegroundActive &&
                [scene isKindOfClass:[UIWindowScene class]]) {
                for (UIWindow *window in scene.windows) {
                    if (window.isKeyWindow) return window;
                }
            }
        }
    }
    return [UIApplication sharedApplication].keyWindow;
}

+ (void)presentKeyLockWithError:(NSString *)errorMsg buyURL:(NSString *)buyURL {
    UIWindow *win = [self findKeyWindow];
    if (!win) return;
    for (UIView *v in win.subviews) {
        if ([v isKindOfClass:[LiquidGlassKeyView class]]) [v removeFromSuperview];
    }
    LiquidGlassKeyView *view = [[LiquidGlassKeyView alloc] initWithFrame:win.bounds
                                                                unlocked:NO
                                                                   title:@"Xác Thực Bản Quyền"
                                                                 message:errorMsg ?: @"Vui lòng nhập API Key để mở khóa và sử dụng ứng dụng."
                                                              buttonText:@"Kích Hoạt Ngay"
                                                                     url:buyURL ?: kDefaultBuyURL];
    [win addSubview:view];
    [view animateIn];
}

+ (void)presentUnlockedAlertWithData:(NSDictionary *)data {
    UIWindow *win = [self findKeyWindow];
    if (!win) return;
    for (UIView *v in win.subviews) {
        if ([v isKindOfClass:[LiquidGlassKeyView class]]) [v removeFromSuperview];
    }
    NSString *title = data[@"title"] ?: @"Kích Hoạt Thành Công";
    NSString *msg   = data[@"message"] ?: @"";
    NSString *btn   = data[@"button_text"] ?: @"Truy Cập";
    NSString *url   = data[@"url"] ?: kDefaultBuyURL;

    LiquidGlassKeyView *view = [[LiquidGlassKeyView alloc] initWithFrame:win.bounds
                                                                unlocked:YES
                                                                   title:title
                                                                 message:msg
                                                              buttonText:btn
                                                                     url:url];
    [win addSubview:view];
    [view animateIn];
}

- (instancetype)initWithFrame:(CGRect)frame
                     unlocked:(BOOL)unlocked
                        title:(NSString *)title
                      message:(NSString *)message
                   buttonText:(NSString *)buttonText
                          url:(NSString *)urlString {
    self = [super initWithFrame:frame];
    if (self) {
        _isUnlockedMode = unlocked;
        _actionURL = [urlString copy];
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.0];
        [self buildGlassUIWithTitle:title message:message buttonText:buttonText];
    }
    return self;
}

- (void)buildGlassUIWithTitle:(NSString *)title message:(NSString *)message buttonText:(NSString *)buttonText {
    CGFloat cardWidth = MIN(self.bounds.size.width - 44.0, 345.0);

    if (!self.isUnlockedMode) {
        UIVisualEffectView *bgBlur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleDark]];
        bgBlur.frame = self.bounds;
        bgBlur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:bgBlur];
    }

    self.cardContainer = [[UIView alloc] init];
    self.cardContainer.translatesAutoresizingMaskIntoConstraints = NO;
    self.cardContainer.layer.shadowColor = [UIColor blackColor].CGColor;
    self.cardContainer.layer.shadowOpacity = 0.45;
    self.cardContainer.layer.shadowOffset = CGSizeMake(0, 18);
    self.cardContainer.layer.shadowRadius = 28.0;
    [self addSubview:self.cardContainer];

    UIBlurEffect *blurEffect;
    if (@available(iOS 13.0, *)) {
        blurEffect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark];
    } else {
        blurEffect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleDark];
    }

    UIVisualEffectView *glassView = [[UIVisualEffectView alloc] initWithEffect:blurEffect];
    glassView.translatesAutoresizingMaskIntoConstraints = NO;
    glassView.layer.cornerRadius = 28.0;
    glassView.clipsToBounds = YES;
    if (@available(iOS 13.0, *)) {
        glassView.layer.cornerCurve = kCACornerCurveContinuous;
    }
    glassView.layer.borderWidth = 1.2;
    glassView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.35].CGColor;
    [self.cardContainer addSubview:glassView];

    UIView *sheenView = [[UIView alloc] init];
    sheenView.translatesAutoresizingMaskIntoConstraints = NO;
    sheenView.userInteractionEnabled = NO;
    [glassView.contentView addSubview:sheenView];

    CAGradientLayer *glassGradient = [CAGradientLayer layer];
    glassGradient.frame = CGRectMake(0, 0, cardWidth, 380);
    glassGradient.colors = @[
        (id)[UIColor colorWithWhite:1.0 alpha:0.22].CGColor,
        (id)[UIColor colorWithWhite:1.0 alpha:0.04].CGColor,
        (id)[UIColor colorWithRed:0.35 green:0.75 blue:1.0 alpha:0.12].CGColor
    ];
    glassGradient.locations = @[@0.0, @0.45, @1.0];
    glassGradient.startPoint = CGPointMake(0.0, 0.0);
    glassGradient.endPoint = CGPointMake(1.0, 1.0);
    [sheenView.layer addSublayer:glassGradient];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 13.0;
    stack.alignment = UIStackViewAlignmentFill;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [glassView.contentView addSubview:stack];

    UILabel *iconLabel = [[UILabel alloc] init];
    iconLabel.text = self.isUnlockedMode ? @"✦" : @"🔒";
    iconLabel.font = [UIFont systemFontOfSize:26 weight:UIFontWeightBold];
    iconLabel.textColor = [UIColor whiteColor];
    iconLabel.textAlignment = NSTextAlignmentCenter;
    [stack addArrangedSubview:iconLabel];

    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.text = title;
    titleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightBold];
    titleLabel.textColor = [UIColor whiteColor];
    titleLabel.textAlignment = NSTextAlignmentCenter;
    titleLabel.numberOfLines = 2;
    [stack addArrangedSubview:titleLabel];

    self.statusLabel = [[UILabel alloc] init];
    self.statusLabel.text = message;
    self.statusLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightRegular];
    self.statusLabel.textColor = [UIColor colorWithWhite:0.92 alpha:0.88];
    self.statusLabel.textAlignment = NSTextAlignmentCenter;
    self.statusLabel.numberOfLines = 0;
    [stack addArrangedSubview:self.statusLabel];

    if (!self.isUnlockedMode) {
        UIView *inputBox = [[UIView alloc] init];
        inputBox.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
        inputBox.layer.cornerRadius = 14.0;
        inputBox.layer.borderWidth = 1.0;
        inputBox.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.28].CGColor;
        [inputBox.heightAnchor constraintEqualToConstant:46.0].active = YES;

        self.keyField = [[UITextField alloc] init];
        self.keyField.translatesAutoresizingMaskIntoConstraints = NO;
        self.keyField.textColor = [UIColor whiteColor];
        self.keyField.tintColor = [UIColor whiteColor];
        self.keyField.font = [UIFont monospacedSystemFontOfSize:14.5 weight:UIFontWeightMedium];
        self.keyField.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
        self.keyField.autocorrectionType = UITextAutocorrectionTypeNo;
        self.keyField.delegate = self;
        self.keyField.attributedPlaceholder = [[NSAttributedString alloc] initWithString:@"Nhập hoặc dán Key..."
                                                                              attributes:@{NSForegroundColorAttributeName: [UIColor colorWithWhite:1.0 alpha:0.45]}];
        [inputBox addSubview:self.keyField];

        UIButton *pasteBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        pasteBtn.translatesAutoresizingMaskIntoConstraints = NO;
        [pasteBtn setTitle:@"Dán" forState:UIControlStateNormal];
        [pasteBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        pasteBtn.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        pasteBtn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.18];
        pasteBtn.layer.cornerRadius = 10.0;
        [pasteBtn addTarget:self action:@selector(pasteKeyTapped) forControlEvents:UIControlEventTouchUpInside];
        [inputBox addSubview:pasteBtn];

        [NSLayoutConstraint activateConstraints:@[
            [self.keyField.leadingAnchor constraintEqualToAnchor:inputBox.leadingAnchor constant:12.0],
            [self.keyField.centerYAnchor constraintEqualToAnchor:inputBox.centerYAnchor],
            [self.keyField.trailingAnchor constraintEqualToAnchor:pasteBtn.leadingAnchor constant:-8.0],

            [pasteBtn.trailingAnchor constraintEqualToAnchor:inputBox.trailingAnchor constant:-6.0],
            [pasteBtn.centerYAnchor constraintEqualToAnchor:inputBox.centerYAnchor],
            [pasteBtn.widthAnchor constraintEqualToConstant:48.0],
            [pasteBtn.heightAnchor constraintEqualToConstant:34.0]
        ]];
        [stack addArrangedSubview:inputBox];

        self.activateButton = [UIButton buttonWithType:UIButtonTypeSystem];
        [self.activateButton setTitle:buttonText forState:UIControlStateNormal];
        [self.activateButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        self.activateButton.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
        self.activateButton.backgroundColor = [UIColor colorWithRed:0.15 green:0.55 blue:1.0 alpha:0.85];
        self.activateButton.layer.cornerRadius = 16.0;
        self.activateButton.layer.borderWidth = 1.0;
        self.activateButton.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.45].CGColor;
        [self.activateButton.heightAnchor constraintEqualToConstant:46.0].active = YES;
        [self.activateButton addTarget:self action:@selector(activateTapped) forControlEvents:UIControlEventTouchUpInside];
        [stack addArrangedSubview:self.activateButton];

        UIButton *buyButton = [UIButton buttonWithType:UIButtonTypeSystem];
        [buyButton setTitle:@"Lấy Key / Liên Hệ Admin" forState:UIControlStateNormal];
        [buyButton setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.9] forState:UIControlStateNormal];
        buyButton.titleLabel.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium];
        buyButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
        buyButton.layer.cornerRadius = 16.0;
        [buyButton.heightAnchor constraintEqualToConstant:42.0].active = YES;
        [buyButton addTarget:self action:@selector(openLinkTapped) forControlEvents:UIControlEventTouchUpInside];
        [stack addArrangedSubview:buyButton];
    } else {
        if (self.actionURL.length > 0) {
            UIButton *linkButton = [UIButton buttonWithType:UIButtonTypeSystem];
            [linkButton setTitle:buttonText forState:UIControlStateNormal];
            [linkButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
            linkButton.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
            linkButton.backgroundColor = [UIColor colorWithRed:0.15 green:0.55 blue:1.0 alpha:0.85];
            linkButton.layer.cornerRadius = 16.0;
            linkButton.layer.borderWidth = 1.0;
            linkButton.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.45].CGColor;
            [linkButton.heightAnchor constraintEqualToConstant:46.0].active = YES;
            [linkButton addTarget:self action:@selector(openLinkTapped) forControlEvents:UIControlEventTouchUpInside];
            [stack addArrangedSubview:linkButton];
        }

        UIButton *closeButton = [UIButton buttonWithType:UIButtonTypeSystem];
        [closeButton setTitle:@"Vào Ứng Dụng" forState:UIControlStateNormal];
        [closeButton setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.85] forState:UIControlStateNormal];
        closeButton.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
        closeButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
        closeButton.layer.cornerRadius = 16.0;
        [closeButton.heightAnchor constraintEqualToConstant:42.0].active = YES;
        [closeButton addTarget:self action:@selector(dismissTapped) forControlEvents:UIControlEventTouchUpInside];
        [stack addArrangedSubview:closeButton];
    }

    [NSLayoutConstraint activateConstraints:@[
        [self.cardContainer.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [self.cardContainer.centerYAnchor constraintEqualToAnchor:self.centerYAnchor constant:(self.isUnlockedMode ? 0.0 : -35.0)],
        [self.cardContainer.widthAnchor constraintEqualToConstant:cardWidth],

        [glassView.topAnchor constraintEqualToAnchor:self.cardContainer.topAnchor],
        [glassView.bottomAnchor constraintEqualToAnchor:self.cardContainer.bottomAnchor],
        [glassView.leadingAnchor constraintEqualToAnchor:self.cardContainer.leadingAnchor],
        [glassView.trailingAnchor constraintEqualToAnchor:self.cardContainer.trailingAnchor],

        [sheenView.topAnchor constraintEqualToAnchor:glassView.contentView.topAnchor],
        [sheenView.bottomAnchor constraintEqualToAnchor:glassView.contentView.bottomAnchor],
        [sheenView.leadingAnchor constraintEqualToAnchor:glassView.contentView.leadingAnchor],
        [sheenView.trailingAnchor constraintEqualToAnchor:glassView.contentView.trailingAnchor],

        [stack.topAnchor constraintEqualToAnchor:glassView.contentView.topAnchor constant:22.0],
        [stack.bottomAnchor constraintEqualToAnchor:glassView.contentView.bottomAnchor constant:-20.0],
        [stack.leadingAnchor constraintEqualToAnchor:glassView.contentView.leadingAnchor constant:20.0],
        [stack.trailingAnchor constraintEqualToAnchor:glassView.contentView.trailingAnchor constant:-20.0]
    ]];
}

- (void)pasteKeyTapped {
    NSString *clip = [UIPasteboard generalPasteboard].string;
    if (clip.length > 0) {
        self.keyField.text = [clip stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    }
}

- (void)activateTapped {
    [self endEditing:YES];
    NSString *enteredKey = [self.keyField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (enteredKey.length == 0) {
        self.statusLabel.text = @"Vui lòng nhập Key trước khi kích hoạt!";
        self.statusLabel.textColor = [UIColor colorWithRed:1.0 green:0.45 blue:0.45 alpha:1.0];
        return;
    }

    self.activateButton.enabled = NO;
    [self.activateButton setTitle:@"Đang kiểm tra..." forState:UIControlStateNormal];

    [LiquidGlassKeyView verifyKey:enteredKey completion:^(BOOL valid, NSDictionary *res) {
        dispatch_async(dispatch_get_main_queue(), ^{
            self.activateButton.enabled = YES;
            [self.activateButton setTitle:@"Kích Hoạt Ngay" forState:UIControlStateNormal];

            if (valid) {
                [[NSUserDefaults standardUserDefaults] setObject:enteredKey forKey:kSavedKeyStorage];
                [[NSUserDefaults standardUserDefaults] synchronize];
                [LiquidGlassKeyView presentUnlockedAlertWithData:res];
            } else {
                self.statusLabel.text = res[@"error"] ?: @"Key không hợp lệ!";
                self.statusLabel.textColor = [UIColor colorWithRed:1.0 green:0.45 blue:0.45 alpha:1.0];
            }
        });
    }];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    [self activateTapped];
    return YES;
}

- (void)animateIn {
    self.cardContainer.alpha = 0.0;
    self.cardContainer.transform = CGAffineTransformMakeScale(0.88, 0.88);
    [UIView animateWithDuration:0.45 delay:0 usingSpringWithDamping:0.78 initialSpringVelocity:0.5 options:0 animations:^{
        self.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.4];
        self.cardContainer.alpha = 1.0;
        self.cardContainer.transform = CGAffineTransformIdentity;
    } completion:nil];
}

- (void)dismissTapped {
    [UIView animateWithDuration:0.22 animations:^{
        self.alpha = 0.0;
    } completion:^(BOOL finished) {
        [self removeFromSuperview];
    }];
}

- (void)openLinkTapped {
    NSURL *url = [NSURL URLWithString:self.actionURL];
    if (url && [[UIApplication sharedApplication] canOpenURL:url]) {
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    }
    if (self.isUnlockedMode) {
        [self dismissTapped];
    }
}

@end

__attribute__((constructor))
static void initLiquidKeyDylib(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kLaunchDelay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [LiquidGlassKeyView startVerification];
    });
}
