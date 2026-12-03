#import "HJControllers.h"
#import "HJStore.h"
#import "HJUI.h"

@interface HJSettingsVC () <UITextViewDelegate>
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UIStackView *stack;
@property (nonatomic, strong) UITextView *editor;
@property (nonatomic, strong) UILabel *message;
@end

@implementation HJSettingsVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"设置";
    self.view.backgroundColor = HJBackground();

    self.scroll = [[UIScrollView alloc] init];
    self.scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.scroll];
    [NSLayoutConstraint activateConstraints:@[
        [self.scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];

    self.stack = [[UIStackView alloc] init];
    self.stack.axis = UILayoutConstraintAxisVertical;
    self.stack.spacing = 10;
    self.stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scroll addSubview:self.stack];
    [NSLayoutConstraint activateConstraints:@[
        [self.stack.topAnchor constraintEqualToAnchor:self.scroll.topAnchor constant:16],
        [self.stack.leadingAnchor constraintEqualToAnchor:self.scroll.leadingAnchor constant:16],
        [self.stack.trailingAnchor constraintEqualToAnchor:self.scroll.trailingAnchor constant:-16],
        [self.stack.bottomAnchor constraintEqualToAnchor:self.scroll.bottomAnchor constant:-24],
        [self.stack.widthAnchor constraintEqualToAnchor:self.scroll.widthAnchor constant:-32]
    ]];

    HJStore *store = [HJStore shared];

    [self.stack addArrangedSubview:HJLabel(@"账号", [UIFont boldSystemFontOfSize:16], HJSub())];
    NSString *phoneText = [store.session[@"phone"] length] ? store.session[@"phone"] : @"未登录";
    [self.stack addArrangedSubview:HJLabel([NSString stringWithFormat:@"手机号：%@", phoneText],
                                           [UIFont systemFontOfSize:13], HJText())];
    [self.stack addArrangedSubview:HJLabel([NSString stringWithFormat:@"accessToken：%@",
                                            [store.session[@"accessToken"] length] ? @"已获取" : @"无"],
                                           [UIFont systemFontOfSize:13], HJText())];
    [self.stack addArrangedSubview:HJLabel([NSString stringWithFormat:@"sdkToken：%@",
                                            [store.session[@"sdkToken"] length] ? @"已获取" : @"无"],
                                           [UIFont systemFontOfSize:13], HJText())];
    [self.stack addArrangedSubview:HJLabel([NSString stringWithFormat:@"车辆数：%lu",
                                            (unsigned long)store.vehicles.count],
                                           [UIFont systemFontOfSize:13], HJText())];

    [self.stack addArrangedSubview:HJPrimaryButton(@"刷新 accessToken / sdkToken", self, @selector(refreshToken))];
    [self.stack addArrangedSubview:HJPrimaryButton(@"重新拉取车辆列表", self, @selector(reloadVehicles))];

    [self.stack addArrangedSubview:HJLabel(@"接口配置（可整体改写）", [UIFont boldSystemFontOfSize:16], HJSub())];
    self.editor = [[UITextView alloc] init];
    self.editor.backgroundColor = HJCard();
    self.editor.textColor = HJText();
    self.editor.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular];
    self.editor.text = [store profileJSON];
    self.editor.layer.cornerRadius = 10;
    [self.editor.heightAnchor constraintEqualToConstant:300].active = YES;
    self.editor.delegate = self;
    [self.stack addArrangedSubview:self.editor];

    UIStackView *buttons = [[UIStackView alloc] initWithArrangedSubviews:@[
        HJPrimaryButton(@"保存", self, @selector(saveProfile)),
        HJPrimaryButton(@"从当前重置", self, @selector(resetProfile))
    ]];
    buttons.axis = UILayoutConstraintAxisHorizontal;
    buttons.spacing = 10;
    buttons.distribution = UIStackViewDistributionFillEqually;
    [self.stack addArrangedSubview:buttons];

    self.message = HJLabel(@"", [UIFont systemFontOfSize:12], HJSub());
    [self.stack addArrangedSubview:self.message];

    [self.stack addArrangedSubview:HJRowButton(@"请求日志", self, @selector(openLogs))];
    [self.stack addArrangedSubview:HJRowButton(@"退出登录", self, @selector(signOut))];
}

- (void)refreshToken {
    __weak typeof(self) weakSelf = self;
    [[HJStore shared] refreshSecret:^(NSString *error, id body) {
        weakSelf.message.text = error ? error : @"已刷新";
    }];
}

- (void)reloadVehicles {
    __weak typeof(self) weakSelf = self;
    [[HJStore shared] loadVehicles:^(NSString *error, id body) {
        weakSelf.message.text = error ? error : [NSString stringWithFormat:@"已更新 %lu 辆",
                                                 (unsigned long)[HJStore shared].vehicles.count];
    }];
}

- (void)saveProfile {
    self.message.text = [[HJStore shared] saveProfileJSON:self.editor.text ?: @""];
}

- (void)resetProfile {
    self.editor.text = [[HJStore shared] profileJSON];
    self.message.text = nil;
}

- (void)openLogs {
    [self.navigationController pushViewController:[[HJLogVC alloc] init] animated:YES];
}

- (void)signOut {
    [[HJStore shared] signOut];
    UIWindow *window = self.view.window;
    UIViewController *root = [[UINavigationController alloc] initWithRootViewController:[[HJLoginVC alloc] init]];
    window.rootViewController = root;
    [UIView transitionWithView:window duration:0.25 options:UIViewAnimationOptionTransitionCrossDissolve
                    animations:nil completion:nil];
}

@end

@interface HJLogVC ()
@property (nonatomic, strong) UITextView *textView;
@end

@implementation HJLogVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"请求日志";
    self.view.backgroundColor = HJBackground();
    self.textView = [[UITextView alloc] init];
    self.textView.backgroundColor = HJBackground();
    self.textView.textColor = HJText();
    self.textView.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular];
    self.textView.editable = NO;
    self.textView.text = [[HJStore shared] logText];
    self.textView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.textView];
    [NSLayoutConstraint activateConstraints:@[
        [self.textView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.textView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:12],
        [self.textView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-12],
        [self.textView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
}

@end