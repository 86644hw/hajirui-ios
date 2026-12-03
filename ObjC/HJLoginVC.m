#import "HJControllers.h"
#import "HJStore.h"
#import "HJUI.h"

@interface HJLoginVC ()
@property (nonatomic, strong) UISegmentedControl *mode;
@property (nonatomic, strong) UITextField *phone;
@property (nonatomic, strong) UITextField *code;
@property (nonatomic, strong) UITextField *password;
@property (nonatomic, strong) UIButton *sendButton;
@property (nonatomic, strong) UIView *codeRow;
@property (nonatomic, strong) UIView *passwordRow;
@property (nonatomic, strong) UILabel *tip;
@end

@implementation HJLoginVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"哈基瑞";
    self.view.backgroundColor = HJBackground();

    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"设置" style:UIBarButtonItemStylePlain
                                        target:self action:@selector(openSettings)];

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:scroll.topAnchor constant:24],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.trailingAnchor constant:-20],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.bottomAnchor constant:-24],
        [stack.widthAnchor constraintEqualToAnchor:scroll.widthAnchor constant:-40]
    ]];

    [stack addArrangedSubview:HJLabel(@"哈基瑞", [UIFont boldSystemFontOfSize:30], HJText())];
    [stack addArrangedSubview:HJLabel(@"奇瑞车控 · iOS 自签版 1.0.8", [UIFont systemFontOfSize:13], HJSub())];

    self.mode = [[UISegmentedControl alloc] initWithItems:@[@"短信登录", @"密码登录"]];
    self.mode.selectedSegmentIndex = 0;
    [self.mode addTarget:self action:@selector(modeChanged) forControlEvents:UIControlEventValueChanged];
    [stack addArrangedSubview:self.mode];

    self.phone = HJTextField(@"手机号");
    self.phone.keyboardType = UIKeyboardTypeNumberPad;
    [self.phone.heightAnchor constraintEqualToConstant:44].active = YES;
    [stack addArrangedSubview:self.phone];

    self.code = HJTextField(@"短信验证码");
    self.code.keyboardType = UIKeyboardTypeNumberPad;
    [self.code.heightAnchor constraintEqualToConstant:44].active = YES;
    self.sendButton = HJPrimaryButton(@"获取验证码", self, @selector(sendCode));
    [self.sendButton.widthAnchor constraintEqualToConstant:110].active = YES;

    UIStackView *codeStack = [[UIStackView alloc] initWithArrangedSubviews:@[self.code, self.sendButton]];
    codeStack.axis = UILayoutConstraintAxisHorizontal;
    codeStack.spacing = 10;
    self.codeRow = codeStack;
    [stack addArrangedSubview:self.codeRow];

    self.password = HJTextField(@"登录密码");
    self.password.secureTextEntry = YES;
    [self.password.heightAnchor constraintEqualToConstant:44].active = YES;
    self.passwordRow = self.password;
    self.passwordRow.hidden = YES;
    [stack addArrangedSubview:self.passwordRow];

    UIButton *loginButton = HJPrimaryButton(@"登录", self, @selector(login));
    [stack addArrangedSubview:loginButton];

    self.tip = HJLabel(@"", [UIFont systemFontOfSize:13], HJSub());
    [stack addArrangedSubview:self.tip];

    [stack addArrangedSubview:HJLabel(@"接口地址、请求头都在「设置 → 接口配置」里，形如 ${sdkToken} 的占位符会自动替换。",
                                        [UIFont systemFontOfSize:12], HJSub())];
}

- (void)modeChanged {
    BOOL sms = self.mode.selectedSegmentIndex == 0;
    self.codeRow.hidden = !sms;
    self.passwordRow.hidden = sms;
}

- (void)sendCode {
    NSString *phone = self.phone.text ?: @"";
    if (phone.length < 6) { HJToast(self.view, @"先填手机号"); return; }
    self.sendButton.enabled = NO;
    __weak typeof(self) weakSelf = self;
    [[HJStore shared] sendSMS:phone done:^(NSString *error, id body) {
        weakSelf.sendButton.enabled = YES;
        HJToast(weakSelf.view, error ?: @"验证码已发送");
        if (error) weakSelf.tip.text = error;
    }];
}

- (void)login {
    NSString *phone = self.phone.text ?: @"";
    if (phone.length < 6) { HJToast(self.view, @"先填手机号"); return; }
    __weak typeof(self) weakSelf = self;
    HJResult done = ^(NSString *error, id body) {
        if (error) { weakSelf.tip.text = error; return; }
        weakSelf.tip.text = @"登录成功，正在拉车辆…";
        [[HJStore shared] loadVehicles:^(NSString *e, id b) {}];
        [weakSelf enterHome];
    };
    if (self.mode.selectedSegmentIndex == 0) {
        [[HJStore shared] loginSMS:phone code:self.code.text ?: @"" done:done];
    } else {
        [[HJStore shared] loginPassword:phone password:self.password.text ?: @"" done:done];
    }
}

- (void)enterHome {
    UIWindow *window = self.view.window;
    if (!window) return;
    UIViewController *root = [[UINavigationController alloc] initWithRootViewController:[[HJHomeVC alloc] init]];
    window.rootViewController = root;
    [UIView transitionWithView:window duration:0.25 options:UIViewAnimationOptionTransitionCrossDissolve
                    animations:nil completion:nil];
}

- (void)openSettings {
    [self.navigationController pushViewController:[[HJSettingsVC alloc] init] animated:YES];
}

@end