#import "HJControllers.h"
#import "HJStore.h"
#import "HJUI.h"

@interface HJLoginVC ()
@property (nonatomic, strong) UITextField *phone;
@property (nonatomic, strong) UITextField *code;
@property (nonatomic, strong) UIButton *sendButton;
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

    self.phone = HJTextField(@"手机号");
    self.phone.keyboardType = UIKeyboardTypeNumberPad;
    [self.phone.heightAnchor constraintEqualToConstant:44].active = YES;
    [stack addArrangedSubview:self.phone];

    self.code = HJTextField(@"短信验证码");
    self.code.keyboardType = UIKeyboardTypeNumberPad;
    [self.code.heightAnchor constraintEqualToConstant:44].active = YES;
    self.sendButton = HJPrimaryButton(@"获取", self, @selector(sendCode));
    [self.sendButton.widthAnchor constraintEqualToConstant:90].active = YES;

    UIStackView *codeStack = [[UIStackView alloc] initWithArrangedSubviews:@[self.code, self.sendButton]];
    codeStack.axis = UILayoutConstraintAxisHorizontal;
    codeStack.spacing = 10;
    [stack addArrangedSubview:codeStack];

    [stack addArrangedSubview:HJPrimaryButton(@"登录", self, @selector(login))];

    UIButton *importButton = HJRowButton(@"导入会话备份（从安卓版导出）", self, @selector(importBackup));
    [stack addArrangedSubview:importButton];

    self.tip = HJLabel(@"", [UIFont systemFontOfSize:13], HJSub());
    [stack addArrangedSubview:self.tip];

    [stack addArrangedSubview:HJLabel(@"发码需要滑块验证，服务端只认官方 H5 那套参数；"
                                       "所以先在安卓版点「获取验证码」，把收到的 6 位码填到这里即可登录。",
                                       [UIFont systemFontOfSize:12], HJSub())];
    [stack addArrangedSubview:HJLabel(@"登录成功后会把服务端原始返回导出到「文件 App → 哈基瑞 → last-login.json」。",
                                       [UIFont systemFontOfSize:12], HJSub())];
}

- (void)sendCode {
    NSString *phone = self.phone.text ?: @"";
    if (phone.length < 6) { HJToast(self.view, @"先填手机号"); return; }
    self.sendButton.enabled = NO;
    __weak typeof(self) weakSelf = self;
    [[HJStore shared] sendSMS:phone done:^(NSString *error, id body) {
        weakSelf.sendButton.enabled = YES;
        weakSelf.tip.text = error;
        HJToast(weakSelf.view, error ?: @"验证码已发送");
    }];
}

- (void)login {
    NSString *phone = self.phone.text ?: @"";
    NSString *code = self.code.text ?: @"";
    if (phone.length < 6) { HJToast(self.view, @"先填手机号"); return; }
    if (code.length < 4) { HJToast(self.view, @"先填验证码"); return; }
    self.tip.text = @"登录中…";
    __weak typeof(self) weakSelf = self;
    [[HJStore shared] loginSMS:phone code:code done:^(NSString *error, id body) {
        if (error) {
            weakSelf.tip.text = error;
            return;
        }
        weakSelf.tip.text = @"登录成功";
        [weakSelf enterHome];
    }];
}

- (void)importBackup {
    NSString *text = [UIPasteboard generalPasteboard].string ?: @"";
    if (![text containsString:@"hajirui-session"]) {
        // 退回到 Documents 里的 session-import.json
        NSString *path = [[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject]
                          stringByAppendingPathComponent:@"session-import.json"];
        text = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] ?: @"";
    }
    if (![text containsString:@"hajirui-session"]) {
        self.tip.text = @"没找到备份：先把 JSON 复制到剪贴板，或放进「文件 App → 哈基瑞 → session-import.json」";
        return;
    }
    NSString *error = [[HJStore shared] importSessionBackup:text];
    if (error) { self.tip.text = error; return; }
    self.tip.text = @"会话已导入";
    [self enterHome];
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