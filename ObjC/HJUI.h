#import <UIKit/UIKit.h>

UIColor *HJBackground(void);
UIColor *HJCard(void);
UIColor *HJAccent(void);
UIColor *HJText(void);
UIColor *HJSub(void);

UILabel *HJLabel(NSString *text, UIFont *font, UIColor *color);
UIButton *HJPrimaryButton(NSString *title, id target, SEL action);
UIButton *HJRowButton(NSString *title, id target, SEL action);
UITextField *HJTextField(NSString *placeholder);
UIView *HJCardView(void);
void HJToast(UIView *host, NSString *text);