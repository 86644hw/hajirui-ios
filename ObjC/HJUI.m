#import "HJUI.h"

UIColor *HJBackground(void) { return [UIColor colorWithRed:0.05 green:0.06 blue:0.08 alpha:1.0]; }
UIColor *HJCard(void) { return [UIColor colorWithRed:0.09 green:0.10 blue:0.13 alpha:1.0]; }
UIColor *HJAccent(void) { return [UIColor colorWithRed:1.00 green:0.36 blue:0.21 alpha:1.0]; }
UIColor *HJText(void) { return [UIColor whiteColor]; }
UIColor *HJSub(void) { return [UIColor colorWithWhite:1.0 alpha:0.55]; }

UILabel *HJLabel(NSString *text, UIFont *font, UIColor *color) {
    UILabel *l = [[UILabel alloc] init];
    l.text = text;
    l.font = font ?: [UIFont systemFontOfSize:15];
    l.textColor = color ?: HJText();
    l.numberOfLines = 0;
    return l;
}

UIButton *HJPrimaryButton(NSString *title, id target, SEL action) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    b.backgroundColor = HJAccent();
    b.layer.cornerRadius = 12;
    b.contentEdgeInsets = UIEdgeInsetsMake(12, 16, 12, 16);
    [b addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}

UIButton *HJRowButton(NSString *title, id target, SEL action) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:HJText() forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:16];
    b.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    b.backgroundColor = HJCard();
    b.contentEdgeInsets = UIEdgeInsetsMake(14, 14, 14, 14);
    b.layer.cornerRadius = 10;
    [b addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}

UITextField *HJTextField(NSString *placeholder) {
    UITextField *f = [[UITextField alloc] init];
    f.placeholder = placeholder;
    f.textColor = HJText();
    f.backgroundColor = HJCard();
    f.layer.cornerRadius = 10;
    f.autocapitalizationType = UITextAutocapitalizationTypeNone;
    f.autocorrectionType = UITextAutocorrectionTypeNo;
    f.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 12, 44)];
    f.leftViewMode = UITextFieldViewModeAlways;
    f.rightView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 12, 44)];
    f.rightViewMode = UITextFieldViewModeAlways;
    return f;
}

UIView *HJCardView(void) {
    UIView *v = [[UIView alloc] init];
    v.backgroundColor = HJCard();
    v.layer.cornerRadius = 12;
    return v;
}

void HJToast(UIView *host, NSString *text) {
    if (!host || !text.length) return;
    UILabel *label = HJLabel(text, [UIFont systemFontOfSize:14], [UIColor whiteColor]);
    label.textAlignment = NSTextAlignmentCenter;
    label.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.95];
    label.layer.cornerRadius = 18;
    label.layer.masksToBounds = YES;
    label.translatesAutoresizingMaskIntoConstraints = NO;
    [host addSubview:label];
    [NSLayoutConstraint activateConstraints:@[
        [label.centerXAnchor constraintEqualToAnchor:host.centerXAnchor],
        [label.bottomAnchor constraintEqualToAnchor:host.safeAreaLayoutGuide.bottomAnchor constant:-40],
        [label.widthAnchor constraintLessThanOrEqualToConstant:300]
    ]];
    label.alpha = 0;
    [UIView animateWithDuration:0.2 animations:^{ label.alpha = 1; } completion:^(BOOL finished) {
        [UIView animateWithDuration:0.3 delay:1.6 options:0 animations:^{ label.alpha = 0; } completion:^(BOOL done) {
            [label removeFromSuperview];
        }];
    }];
}