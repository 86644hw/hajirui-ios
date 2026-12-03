#import <Foundation/Foundation.h>

typedef void (^HJResult)(NSString *error, id body);

@interface HJStore : NSObject

@property (nonatomic, strong) NSMutableDictionary *profile;
@property (nonatomic, strong) NSMutableDictionary *session;
@property (nonatomic, strong) NSMutableArray *logs;      // @{@"t":NSDate,@"title":,@"detail":}
@property (nonatomic, strong) NSArray *vehicles;         // @{@"id",@"name",@"vin",@"series"}

+ (instancetype)shared;

- (BOOL)isSignedIn;
- (void)signOut;
- (void)log:(NSString *)title detail:(NSString *)detail;
- (NSString *)logText;

- (NSArray *)groups;                                     // @{@"key",@"title"}
- (NSArray *)controlsInGroup:(NSString *)key;            // @{@"id",@"spec"}

- (void)sendSMS:(NSString *)phone done:(HJResult)done;
- (void)loginSMS:(NSString *)phone code:(NSString *)code done:(HJResult)done;
- (void)loginPassword:(NSString *)phone password:(NSString *)password done:(HJResult)done;
- (void)refreshSecret:(HJResult)done;
- (void)loadVehicles:(HJResult)done;
- (void)runControl:(NSDictionary *)spec values:(NSDictionary *)values done:(HJResult)done;

- (NSString *)profileJSON;
- (NSString *)saveProfileJSON:(NSString *)text;
- (NSString *)importSessionBackup:(NSString *)raw;

@end