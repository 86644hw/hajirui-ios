#import "HJControllers.h"
#import "HJStore.h"
#import "HJUI.h"

@interface HJHomeVC ()
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UIStackView *stack;
@property (nonatomic, strong) NSArray *rowItems;
@end

@implementation HJHomeVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"哈基瑞";
    self.view.backgroundColor = HJBackground();
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"设置" style:UIBarButtonItemStylePlain
                                        target:self action:@selector(openSettings)];
    self.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"刷新" style:UIBarButtonItemStylePlain
                                        target:self action:@selector(refresh)];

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

    [self rebuild];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if ([HJStore shared].vehicles.count == 0 && [HJStore shared].isSignedIn) {
        [self refresh];
    }
}

- (void)refresh {
    __weak typeof(self) weakSelf = self;
    [[HJStore shared] loadVehicles:^(NSString *error, id body) {
        [weakSelf rebuild];
        if (error) HJToast(weakSelf.view, error);
    }];
}

- (void)rebuild {
    for (UIView *v in [self.stack.arrangedSubviews copy]) {
        [self.stack removeArrangedSubview:v];
        [v removeFromSuperview];
    }

    [self.stack addArrangedSubview:HJLabel(@"车辆", [UIFont boldSystemFontOfSize:16], HJSub())];
    NSArray *vehicles = [HJStore shared].vehicles;
    if (vehicles.count == 0) {
        [self.stack addArrangedSubview:HJLabel(@"暂无车辆数据，点左上角「刷新」重试", [UIFont systemFontOfSize:14], HJSub())];
    } else {
        for (NSDictionary *v in vehicles) {
            UIView *card = HJCardView();
            UIStackView *inner = [[UIStackView alloc] init];
            inner.axis = UILayoutConstraintAxisVertical;
            inner.spacing = 3;
            inner.translatesAutoresizingMaskIntoConstraints = NO;
            [card addSubview:inner];
            [NSLayoutConstraint activateConstraints:@[
                [inner.topAnchor constraintEqualToAnchor:card.topAnchor constant:12],
                [inner.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
                [inner.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14],
                [inner.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-12]
            ]];
            [inner addArrangedSubview:HJLabel(v[@"name"], [UIFont boldSystemFontOfSize:17], HJText())];
            [inner addArrangedSubview:HJLabel(v[@"vin"], [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular], HJSub())];
            NSString *series = v[@"series"];
            if (series.length) [inner addArrangedSubview:HJLabel(series, [UIFont systemFontOfSize:12], HJSub())];
            [self.stack addArrangedSubview:card];
        }
    }

    NSMutableArray *items = [NSMutableArray array];
    for (NSDictionary *group in [[HJStore shared] groups]) {
        [self.stack addArrangedSubview:HJLabel(group[@"title"], [UIFont boldSystemFontOfSize:16], HJSub())];
        for (NSDictionary *item in [[HJStore shared] controlsInGroup:group[@"key"]]) {
            NSDictionary *spec = item[@"spec"];
            NSString *label = item[@"label"] ?: @"";
            BOOL dangerous = [spec[@"dangerous"] boolValue];
            NSString *title = dangerous ? [label stringByAppendingString:@"   ⚠︎"] : label;
            UIButton *row = HJRowButton(title, self, @selector(tapRow:));
            row.tag = items.count;
            [items addObject:item];
            [self.stack addArrangedSubview:row];
        }
    }
    self.rowItems = items;
}

- (void)tapRow:(UIButton *)sender {
    if (sender.tag < 0 || sender.tag >= (NSInteger)self.rowItems.count) return;
    NSDictionary *item = self.rowItems[sender.tag];
    HJControlVC *vc = [[HJControlVC alloc] initWithItem:item];
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)openSettings {
    [self.navigationController pushViewController:[[HJSettingsVC alloc] init] animated:YES];
}

@end