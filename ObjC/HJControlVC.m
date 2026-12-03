#import "HJControllers.h"
#import "HJStore.h"
#import "HJUI.h"

@interface HJControlVC ()
@property (nonatomic, strong) NSDictionary *item;
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UIStackView *stack;
@property (nonatomic, strong) NSMutableArray *fieldNames;
@property (nonatomic, strong) NSMutableArray *fieldInputs;
@property (nonatomic, strong) UILabel *result;
@end

@implementation HJControlVC

- (instancetype)initWithItem:(NSDictionary *)item {
    self = [super init];
    if (self) _item = item;
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = HJBackground();
    NSDictionary *spec = self.item[@"spec"] ?: @{};
    self.title = self.item[@"label"] ?: @"车控";

    self.fieldNames = [NSMutableArray array];
    self.fieldInputs = [NSMutableArray array];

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

    UIView *head = HJCardView();
    UIStackView *headStack = [[UIStackView alloc] init];
    headStack.axis = UILayoutConstraintAxisVertical;
    headStack.spacing = 4;
    headStack.translatesAutoresizingMaskIntoConstraints = NO;
    [head addSubview:headStack];
    [NSLayoutConstraint activateConstraints:@[
        [headStack.topAnchor constraintEqualToAnchor:head.topAnchor constant:12],
        [headStack.leadingAnchor constraintEqualToAnchor:head.leadingAnchor constant:14],
        [headStack.trailingAnchor constraintEqualToAnchor:head.trailingAnchor constant:-14],
        [headStack.bottomAnchor constraintEqualToAnchor:head.bottomAnchor constant:-12]
    ]];
    [headStack addArrangedSubview:HJLabel(self.item[@"label"] ?: @"", [UIFont boldSystemFontOfSize:18], HJText())];
    [headStack addArrangedSubview:HJLabel(spec[@"path"] ?: @"",
                                          [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular], HJSub())];
    NSDictionary *constants = [spec[@"constants"] isKindOfClass:[NSDictionary class]] ? spec[@"constants"] : nil;
    if (constants.count) {
        NSMutableArray *parts = [NSMutableArray array];
        for (NSString *k in constants) [parts addObject:[NSString stringWithFormat:@"%@=%@", k, constants[k]]];
        [headStack addArrangedSubview:HJLabel([@"常量：" stringByAppendingString:[parts componentsJoinedByString:@", "]],
                                              [UIFont systemFontOfSize:11], HJSub())];
    }
    if ([spec[@"dangerous"] boolValue]) {
        [headStack addArrangedSubview:HJLabel(@"高危操作", [UIFont systemFontOfSize:12], HJAccent())];
    }
    [self.stack addArrangedSubview:head];

    NSDictionary *fields = [spec[@"fields"] isKindOfClass:[NSDictionary class]] ? spec[@"fields"] : @{};
    NSArray *names = [[fields allKeys] sortedArrayUsingSelector:@selector(compare:)];
    if (names.count == 0) {
        [self.stack addArrangedSubview:HJLabel(@"无需参数", [UIFont systemFontOfSize:13], HJSub())];
    }
    for (NSString *name in names) {
        NSDictionary *fs = [fields[name] isKindOfClass:[NSDictionary class]] ? fields[name] : @{};
        [self.stack addArrangedSubview:[self rowForField:name spec:fs]];
    }

    [self.stack addArrangedSubview:HJPrimaryButton(@"执行", self, @selector(run))];

    self.result = HJLabel(@"", [UIFont systemFontOfSize:13], HJSub());
    [self.stack addArrangedSubview:self.result];
}

- (UIView *)rowForField:(NSString *)name spec:(NSDictionary *)fs {
    UIView *card = HJCardView();
    UIStackView *row = [[UIStackView alloc] init];
    row.axis = UILayoutConstraintAxisVertical;
    row.spacing = 8;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:card.topAnchor constant:12],
        [row.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
        [row.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14],
        [row.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-12]
    ]];
    [row addArrangedSubview:HJLabel(name, [UIFont systemFontOfSize:14], HJSub())];

    NSArray *allowed = [fs[@"allowedValues"] isKindOfClass:[NSArray class]] ? fs[@"allowedValues"] : nil;
    NSString *type = fs[@"type"] ?: @"string";

    if (allowed.count) {
        NSArray *items = allowed.count > 4 ? [allowed subarrayWithRange:NSMakeRange(0, 4)] : allowed;
        UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:items];
        seg.selectedSegmentIndex = 0;
        [row addArrangedSubview:seg];
        [self.fieldNames addObject:name];
        [self.fieldInputs addObject:seg];
    } else if ([type isEqualToString:@"boolean"] || [type isEqualToString:@"bool"]) {
        UISwitch *sw = [[UISwitch alloc] init];
        sw.onTintColor = HJAccent();
        [row addArrangedSubview:sw];
        [self.fieldNames addObject:name];
        [self.fieldInputs addObject:sw];
    } else {
        UITextField *field = HJTextField(@"值");
        [field.heightAnchor constraintEqualToConstant:40].active = YES;
        if ([type isEqualToString:@"integer"] || [type isEqualToString:@"number"]) {
            field.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
        }
        [row addArrangedSubview:field];
        [self.fieldNames addObject:name];
        [self.fieldInputs addObject:field];
    }
    return card;
}

- (void)run {
    NSMutableDictionary *values = [NSMutableDictionary dictionary];
    for (NSUInteger i = 0; i < self.fieldNames.count; i++) {
        NSString *name = self.fieldNames[i];
        UIView *input = self.fieldInputs[i];
        if ([input isKindOfClass:[UITextField class]]) {
            values[name] = ((UITextField *)input).text ?: @"";
        } else if ([input isKindOfClass:[UISwitch class]]) {
            values[name] = ((UISwitch *)input).on ? @"1" : @"0";
        } else if ([input isKindOfClass:[UISegmentedControl class]]) {
            UISegmentedControl *seg = (UISegmentedControl *)input;
            NSInteger index = seg.selectedSegmentIndex;
            if (index >= 0 && index < (NSInteger)seg.numberOfSegments) {
                values[name] = [seg titleForSegmentAtIndex:index] ?: @"";
            }
        }
    }

    self.result.text = @"下发中…";
    __weak typeof(self) weakSelf = self;
    [[HJStore shared] runControl:self.item[@"spec"] values:values done:^(NSString *error, id body) {
        weakSelf.result.text = error ? error : @"已下发，原始响应见「设置 → 请求日志」";
    }];
}

@end