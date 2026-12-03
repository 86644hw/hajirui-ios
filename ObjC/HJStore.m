#import "HJStore.h"

static NSString *HJStr(id v) {
    if ([v isKindOfClass:[NSString class]]) return v;
    if ([v isKindOfClass:[NSNumber class]]) return [v stringValue];
    return nil;
}

static id HJDeepFind(id node, NSArray *keys, int depth) {
    if (node == nil || depth > 8) return nil;
    if ([node isKindOfClass:[NSDictionary class]]) {
        for (NSString *k in keys) {
            id v = [(NSDictionary *)node objectForKey:k];
            if (v != nil && v != [NSNull null]) return v;
        }
        for (id v in [(NSDictionary *)node allValues]) {
            id r = HJDeepFind(v, keys, depth + 1);
            if (r) return r;
        }
    } else if ([node isKindOfClass:[NSArray class]]) {
        for (id v in (NSArray *)node) {
            id r = HJDeepFind(v, keys, depth + 1);
            if (r) return r;
        }
    }
    return nil;
}

static NSString *HJPretty(id obj) {
    if (obj == nil) return @"<空>";
    if ([NSJSONSerialization isValidJSONObject:obj]) {
        NSData *d = [NSJSONSerialization dataWithJSONObject:obj
                                                    options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys
                                                      error:nil];
        if (d) return [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
    }
    return [obj description];
}

@interface HJStore ()
@property (nonatomic, strong) NSMutableDictionary *catalog;
@property (nonatomic, strong) NSMutableArray *catalogGroups;
@end

@implementation HJStore

+ (instancetype)shared {
    static HJStore *store = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ store = [[HJStore alloc] init]; });
    return store;
}

- (NSString *)docPath:(NSString *)name {
    NSString *dir = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    return [dir stringByAppendingPathComponent:name];
}

- (id)readJSON:(NSString *)name {
    NSData *d = [NSData dataWithContentsOfFile:[self docPath:name]];
    if (!d) return nil;
    return [NSJSONSerialization JSONObjectWithData:d options:NSJSONReadingMutableContainers error:nil];
}

- (void)writeJSON:(id)obj name:(NSString *)name {
    NSData *d = [NSJSONSerialization dataWithJSONObject:obj options:NSJSONWritingPrettyPrinted error:nil];
    if (d) [d writeToFile:[self docPath:name] atomically:YES];
}

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    id savedProfile = [self readJSON:@"profile.json"];
    self.profile = [savedProfile isKindOfClass:[NSDictionary class]]
        ? [savedProfile mutableCopy]
        : [[self defaultProfile] mutableCopy];

    id savedSession = [self readJSON:@"session.json"];
    self.session = [savedSession isKindOfClass:[NSDictionary class]]
        ? [savedSession mutableCopy]
        : [@{@"phone": @"", @"userId": @"", @"accessToken": @"", @"refreshToken": @"",
             @"sdkToken": @"", @"tspToken": @""} mutableCopy];

    self.logs = [NSMutableArray array];
    self.vehicles = @[];
    [self reloadCatalog];
    return self;
}

- (NSDictionary *)defaultProfile {
    return @{
        @"uaaBase": @"https://uaa2c.chery.cn",
        @"lionBase": @"https://app-lioncloud.mychery.com",
        @"consumerBase": @"https://mobile-consumer-sapp.chery.cn",
        @"driveBase": @"https://cloudrivechery.mychery.com",
        @"smsPath": @"/api/v1/common/mobile/sms",
        @"smsLoginPath": @"/api/v1/uaa/mobile/mobile-code-login",
        @"passwordLoginPath": @"/iapp/user/loginWithBody2",
        @"refreshPath": @"/api/v1/uaa/oauth/refresh-token",
        @"secretPath": @"/api/v1/common/secret",
        @"appSecretPath": @"/api/v1/uaa/mobile/token/secret/app",
        @"vehicleListPath": @"/iapp/appUserCar/v2/myCarList",
        @"commonHeaders": @{
            @"Content-Type": @"application/json; charset=utf-8",
            @"User-Agent": @"okhttp/5.2.1",
            @"Accept-Language": @"zh-CN",
            @"agent": @"android",
            @"request-channel": @"app",
            @"appVersion": @"3.8.6",
            @"appVersionCode": @"26111301"
        },
        @"controlHeaders": @{
            @"sdkToken": @"${sdkToken}",
            @"userId": @"${userId}",
            @"Accept": @"application/json",
            @"Content-Type": @"application/json"
        },
        @"smsTemplate": @"register_verification_code",
        @"extraSmsParams": @{},
        @"extraSmsLoginParams": @{},
        @"extraPasswordParams": @{}
    };
}

- (void)reloadCatalog {
    NSMutableDictionary *controls = [NSMutableDictionary dictionary];
    NSString *path = [[NSBundle mainBundle] pathForResource:@"control_catalog" ofType:@"json"];
    if (path) {
        NSData *d = [NSData dataWithContentsOfFile:path];
        id root = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil;
        id c = [root isKindOfClass:[NSDictionary class]] ? [root objectForKey:@"controls"] : nil;
        if ([c isKindOfClass:[NSDictionary class]]) controls = c;
    }
    self.catalog = controls;

    NSMutableArray *order = [NSMutableArray array];
    NSMutableDictionary *titles = [NSMutableDictionary dictionary];
    for (NSString *cid in controls) {
        id spec = controls[cid];
        NSString *cat = HJStr([spec objectForKey:@"category"]) ?: @"assist";
        if (![order containsObject:cat]) [order addObject:cat];
        titles[cat] = @YES;
    }
    NSArray *known = @[@"energy", @"body", @"cabin", @"assist"];
    NSMutableArray *groups = [NSMutableArray array];
    NSMutableDictionary *titleMap = [@{@"energy": @"能量", @"body": @"车身",
                                      @"cabin": @"座舱", @"assist": @"辅助"} mutableCopy];
    NSMutableArray *sortedOrder = [NSMutableArray array];
    for (NSString *k in known) if ([order containsObject:k]) [sortedOrder addObject:k];
    for (NSString *k in [order sortedArrayUsingSelector:@selector(compare:)]) {
        if (![sortedOrder containsObject:k]) [sortedOrder addObject:k];
    }
    for (NSString *k in sortedOrder) {
        [groups addObject:@{@"key": k, @"title": (titleMap[k] ?: k)}];
    }
    self.catalogGroups = groups;
}

- (NSArray *)groups {
    return self.catalogGroups;
}

- (NSArray *)controlsInGroup:(NSString *)key {
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *cid in self.catalog) {
        NSDictionary *spec = self.catalog[cid];
        if (![HJStr(spec[@"category"]) isEqualToString:key]) continue;
        [out addObject:@{@"id": cid, @"spec": spec, @"label": HJStr(spec[@"label"]) ?: cid}];
    }
    [out sortUsingComparator:^NSComparisonResult(id a, id b) {
        return [a[@"label"] compare:b[@"label"]];
    }];
    return out;
}

- (BOOL)isSignedIn {
    return [self.session[@"accessToken"] length] > 0 || [self.session[@"sdkToken"] length] > 0;
}

- (void)signOut {
    self.session = [@{@"phone": @"", @"userId": @"", @"accessToken": @"", @"refreshToken": @"",
                      @"sdkToken": @"", @"tspToken": @""} mutableCopy];
    self.vehicles = @[];
    [self writeJSON:self.session name:@"session.json"];
    [self log:@"退出登录" detail:@"本地会话已清除"];
}

- (void)log:(NSString *)title detail:(NSString *)detail {
    NSString *t = title ?: @"";
    NSString *d = detail ?: @"";
    [self.logs insertObject:@{@"title": t, @"detail": d, @"time": [NSDate date]} atIndex:0];
    while (self.logs.count > 200) [self.logs removeLastObject];
}

- (NSString *)logText {
    NSDateFormatter *f = [[NSDateFormatter alloc] init];
    f.dateFormat = @"HH:mm:ss";
    NSMutableArray *lines = [NSMutableArray array];
    for (NSDictionary *line in self.logs) {
        [lines addObject:[NSString stringWithFormat:@"%@  %@\n%@",
                          [f stringFromDate:line[@"time"]], line[@"title"], line[@"detail"]]];
    }
    return lines.count ? [lines componentsJoinedByString:@"\n\n"] : @"暂无请求";
}

- (NSString *)expand:(NSString *)template {
    NSMutableString *s = [template mutableCopy];
    NSDictionary *map = @{
        @"${sdkToken}": HJStr(self.session[@"sdkToken"]) ?: @"",
        @"${accessToken}": HJStr(self.session[@"accessToken"]) ?: @"",
        @"${refreshToken}": HJStr(self.session[@"refreshToken"]) ?: @"",
        @"${userId}": HJStr(self.session[@"userId"]) ?: @"",
        @"${phone}": HJStr(self.session[@"phone"]) ?: @""
    };
    for (NSString *key in map) {
        [s replaceOccurrencesOfString:key withString:map[key] options:0 range:NSMakeRange(0, s.length)];
    }
    return s;
}

- (NSDictionary *)headersWith:(NSDictionary *)extra {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    id common = self.profile[@"commonHeaders"];
    if ([common isKindOfClass:[NSDictionary class]]) {
        for (NSString *k in common) out[k] = HJStr(common[k]) ?: @"";
    }
    for (NSString *k in extra) out[k] = [self expand:HJStr(extra[k]) ?: @""];
    return out;
}

- (void)requestBase:(NSString *)base
               path:(NSString *)path
             method:(NSString *)method
            headers:(NSDictionary *)headers
               json:(NSDictionary *)json
               done:(void (^)(NSInteger status, id body))done {

    NSString *root = [base hasSuffix:@"/"] ? [base substringToIndex:base.length - 1] : base;
    NSString *tail = [path hasPrefix:@"/"] ? path : [@"/" stringByAppendingString:path];
    NSURL *url = [NSURL URLWithString:[root stringByAppendingString:tail]];
    if (!url) { done(0, nil); return; }

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.HTTPMethod = method ?: @"POST";
    req.timeoutInterval = 20;
    for (NSString *k in headers) [req setValue:headers[k] forHTTPHeaderField:k];
    if (json) {
        NSData *body = [NSJSONSerialization dataWithJSONObject:json options:0 error:nil];
        req.HTTPBody = body;
        [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    }

    NSURLSessionDataTask *task =
        [[NSURLSession sharedSession] dataTaskWithRequest:req
                                        completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
            NSInteger status = [(NSHTTPURLResponse *)resp statusCode];
            id body = nil;
            if (data.length) {
                body = [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingAllowFragments error:nil];
                if (!body) body = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
            }
            dispatch_async(dispatch_get_main_queue(), ^{ done(status, body ?: (err.localizedDescription ?: @"")); });
        }];
    [task resume];
}

- (void)adopt:(id)body phone:(NSString *)phone {
    if (![self.session[@"phone"] length] && phone) self.session[@"phone"] = phone;
    NSDictionary *table = @{
        @"accessToken": @[@"access_token", @"accessToken", @"token"],
        @"refreshToken": @[@"refresh_token", @"refreshToken", @"refreshTokenValue"],
        @"sdkToken": @[@"sdk_token", @"sdkToken"],
        @"tspToken": @[@"tsp_token", @"tspToken"],
        @"userId": @[@"userId", @"user_id", @"dtspUserId", @"stspUserId"]
    };
    for (NSString *key in table) {
        NSString *v = HJStr(HJDeepFind(body, table[key], 0));
        if (v.length) self.session[key] = v;
    }
    [self writeJSON:self.session name:@"session.json"];
}

- (void)sendSMS:(NSString *)phone done:(HJResult)done {
    NSString *base = self.profile[@"uaaBase"];
    NSString *path = self.profile[@"smsPath"];
    NSMutableDictionary *body = [@{@"mobile": phone ?: @"",
                                   @"template": HJStr(self.profile[@"smsTemplate"]) ?: @"register_verification_code"}
                                 mutableCopy];
    id extra = self.profile[@"extraSmsParams"];
    if ([extra isKindOfClass:[NSDictionary class]]) [body addEntriesFromDictionary:extra];

    [self requestBase:base path:path method:@"POST" headers:[self headersWith:@{}] json:body
                 done:^(NSInteger status, id resp) {
        NSString *text = HJPretty(resp);
        [self log:@"发送验证码" detail:[NSString stringWithFormat:@"HTTP %ld\n%@", (long)status, text]];
        NSString *msg = HJStr(HJDeepFind(resp, @[@"error", @"message", @"msg"], 0)) ?: @"";
        if ([msg containsString:@"slide"] || [msg containsString:@"滑动"] || [msg containsString:@"Slip verification"]) {
            done(@"服务端要求滑块验证：先在安卓版点一次「获取验证码」，再回这里输验证码", resp);
            return;
        }
        if (status >= 400) { done([NSString stringWithFormat:@"发送失败 HTTP %ld %@", (long)status, msg], resp); return; }
        done(nil, resp);
    }];
}

- (void)loginSMS:(NSString *)phone code:(NSString *)code done:(HJResult)done {
    NSMutableDictionary *body = [@{@"mobile": phone ?: @"",
                                   @"verificationCode": code ?: @""} mutableCopy];
    id extra = self.profile[@"extraSmsLoginParams"];
    if ([extra isKindOfClass:[NSDictionary class]]) [body addEntriesFromDictionary:extra];

    [self requestBase:self.profile[@"uaaBase"] path:self.profile[@"smsLoginPath"]
               method:@"POST" headers:[self headersWith:@{}] json:body
                 done:^(NSInteger status, id resp) {
        [self log:@"验证码登录" detail:[NSString stringWithFormat:@"HTTP %ld\n%@", (long)status, HJPretty(resp)]];
        [self writeJSON:(resp ?: @{}) name:@"last-login.json"];
        if (status >= 400) {
            NSString *msg = HJStr(HJDeepFind(resp, @[@"error", @"message", @"msg"], 0)) ?: @"";
            done(msg.length ? msg : [NSString stringWithFormat:@"登录失败 HTTP %ld", (long)status], resp);
            return;
        }
        [self adopt:resp phone:phone];
        if (![self isSignedIn]) { done(@"返回里没找到 token（已导出到「文件/哈基瑞/last-login.json」，发我）", resp); return; }
        done(nil, resp);
    }];
}

- (void)loginPassword:(NSString *)phone password:(NSString *)password done:(HJResult)done {
    NSMutableDictionary *body = [@{@"loginName": phone ?: @"",
                                   @"phone": phone ?: @"",
                                   @"password": password ?: @""} mutableCopy];
    id extra = self.profile[@"extraPasswordParams"];
    if ([extra isKindOfClass:[NSDictionary class]]) [body addEntriesFromDictionary:extra];

    [self requestBase:self.profile[@"consumerBase"] path:self.profile[@"passwordLoginPath"]
               method:@"POST" headers:[self headersWith:@{}] json:body
                 done:^(NSInteger status, id resp) {
        [self log:@"密码登录" detail:[NSString stringWithFormat:@"HTTP %ld\n%@", (long)status, HJPretty(resp)]];
        if (status >= 400) { done([NSString stringWithFormat:@"登录失败 HTTP %ld", (long)status], resp); return; }
        [self adopt:resp phone:phone];
        if (![self isSignedIn]) { done(@"返回里没找到 token，去设置里校准接口", resp); return; }
        [self refreshSecret:^(NSString *e, id b) { done(nil, resp); }];
    }];
}

- (void)refreshSecret:(HJResult)done {
    NSString *token = HJStr(self.session[@"accessToken"]);
    if (!token.length) { done(@"缺少 accessToken", nil); return; }
    NSDictionary *h = @{@"Authorization": token, @"access_token": token};
    [self requestBase:self.profile[@"uaaBase"] path:self.profile[@"appSecretPath"]
               method:@"POST" headers:[self headersWith:h] json:@{}
                 done:^(NSInteger status, id resp) {
        [self log:@"换取 sdkToken" detail:[NSString stringWithFormat:@"HTTP %ld\n%@", (long)status, HJPretty(resp)]];
        if (status < 400) [self adopt:resp phone:nil];
        done(status < 400 ? nil : [NSString stringWithFormat:@"HTTP %ld", (long)status], resp);
    }];
}

- (void)loadVehicles:(HJResult)done {
    NSDictionary *h = @{@"Authorization": self.session[@"accessToken"] ?: @"",
                        @"access_token": self.session[@"accessToken"] ?: @""};
    [self requestBase:self.profile[@"consumerBase"] path:self.profile[@"vehicleListPath"]
               method:@"GET" headers:[self headersWith:h] json:nil
                 done:^(NSInteger status, id resp) {
        [self log:@"车辆列表" detail:[NSString stringWithFormat:@"HTTP %ld\n%@", (long)status, HJPretty(resp)]];
        if (status >= 400) { done([NSString stringWithFormat:@"HTTP %ld", (long)status], resp); return; }
        self.vehicles = [self parseVehicles:resp];
        done(self.vehicles.count ? nil : @"返回里没解析到车辆", resp);
    }];
}

- (NSArray *)parseVehicles:(id)root {
    NSMutableArray *found = [NSMutableArray array];
    NSMutableArray *queue = [NSMutableArray arrayWithObject:(root ?: @{})];
    int guard = 0;
    while (queue.count && guard++ < 500) {
        id node = queue.firstObject;
        [queue removeObjectAtIndex:0];
        if ([node isKindOfClass:[NSDictionary class]]) {
            NSDictionary *d = node;
            NSString *vin = HJStr(d[@"vin"]) ?: HJStr(d[@"VIN"]);
            if (vin.length) {
                NSString *name = HJStr(d[@"nickName"]) ?: HJStr(d[@"vehicleName"]) ?: HJStr(d[@"carName"]) ?: vin;
                NSString *vid = HJStr(d[@"vehicleId"]) ?: HJStr(d[@"id"]) ?: vin;
                NSString *series = HJStr(d[@"seriesName"]) ?: HJStr(d[@"modelName"]) ?: @"";
                [found addObject:@{@"id": vid, @"name": name, @"vin": vin, @"series": series}];
            }
            for (id v in [d allValues]) [queue addObject:v];
        } else if ([node isKindOfClass:[NSArray class]]) {
            for (id v in (NSArray *)node) [queue addObject:v];
        }
    }
    NSMutableArray *unique = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    for (NSDictionary *v in found) {
        if ([seen containsObject:v[@"vin"]]) continue;
        [seen addObject:v[@"vin"]];
        [unique addObject:v];
    }
    return unique;
}

- (void)runControl:(NSDictionary *)spec values:(NSDictionary *)values done:(HJResult)done {
    NSMutableDictionary *body = [NSMutableDictionary dictionary];
    id constants = spec[@"constants"];
    if ([constants isKindOfClass:[NSDictionary class]]) [body addEntriesFromDictionary:constants];

    NSDictionary *fields = [spec[@"fields"] isKindOfClass:[NSDictionary class]] ? spec[@"fields"] : @{};
    for (NSString *name in values) {
        NSString *raw = values[name];
        if (![raw isKindOfClass:[NSString class]] || raw.length == 0) continue;
        NSDictionary *fs = fields[name];
        NSArray *allowed = [fs[@"allowedValues"] isKindOfClass:[NSArray class]] ? fs[@"allowedValues"] : nil;
        NSString *type = HJStr(fs[@"type"]) ?: @"string";
        if (allowed.count) {
            body[name] = raw;
        } else if ([type isEqualToString:@"integer"] || [type isEqualToString:@"int"] || [type isEqualToString:@"long"]) {
            body[name] = @([raw integerValue]);
        } else if ([type isEqualToString:@"boolean"] || [type isEqualToString:@"bool"]) {
            NSString *lower = [raw lowercaseString];
            BOOL yes = [lower isEqualToString:@"1"] || [lower isEqualToString:@"true"] || [lower isEqualToString:@"yes"];
            body[name] = @(yes);
        } else if ([type isEqualToString:@"number"] || [type isEqualToString:@"double"] || [type isEqualToString:@"float"]) {
            body[name] = @([raw doubleValue]);
        } else {
            body[name] = raw;
        }
    }

    NSString *path = HJStr(spec[@"path"]) ?: @"/";
    NSString *label = HJStr(spec[@"label"]) ?: path;
    NSDictionary *h = [self.profile[@"controlHeaders"] isKindOfClass:[NSDictionary class]]
        ? self.profile[@"controlHeaders"] : @{};

    [self requestBase:self.profile[@"lionBase"] path:path method:@"POST"
              headers:[self headersWith:h] json:body
                 done:^(NSInteger status, id resp) {
        [self log:label detail:[NSString stringWithFormat:@"POST %@\n%@\nHTTP %ld\n%@",
                                path, HJPretty(body), (long)status, HJPretty(resp)]];
        if (status >= 400) { done([NSString stringWithFormat:@"HTTP %ld", (long)status], resp); return; }
        NSString *msg = HJStr(HJDeepFind(resp, @[@"message", @"msg", @"errorMsg", @"errMsg"], 0));
        done(msg.length ? msg : nil, resp);
    }];
}

- (NSString *)importSessionBackup:(NSString *)raw {
    NSString *text = [raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!text.length) return @"内容为空";
    NSData *data = [text dataUsingEncoding:NSUTF8StringEncoding];
    id root = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![root isKindOfClass:[NSDictionary class]]) return @"不是有效 JSON";
    NSDictionary *dict = root;
    NSString *format = HJStr(dict[@"format"]);
    if (![format isEqualToString:@"hajirui-session"]) return @"不是哈基瑞会话备份（format 应为 hajirui-session）";
    NSInteger version = [dict[@"version"] integerValue];
    if (version != 1) return [NSString stringWithFormat:@"不支持的备份版本 %ld（只支持 1）", (long)version];

    id sessObj = dict[@"session"];
    if (![sessObj isKindOfClass:[NSDictionary class]]) return @"备份里缺少 session";
    NSDictionary *sess = sessObj;

    NSDictionary *map = @{
        @"refreshToken": @[@"refreshToken", @"refresh_token"],
        @"accessToken": @[@"accessToken", @"access_token"],
        @"sdkToken": @[@"sdkToken", @"sdk_token"],
        @"userId": @[@"userId"],
        @"dtspUserId": @[@"dtspUserId"],
        @"stspUserId": @[@"stspUserId"],
        @"vin": @[@"vin"],
        @"phone": @[@"phone"]
    };
    for (NSString *key in map) {
        for (NSString *src in map[key]) {
            NSString *v = HJStr(sess[src]);
            if (v.length) { self.session[key] = v; break; }
        }
    }
    if (sess[@"platform"] != nil) self.session[@"platform"] = HJStr(sess[@"platform"]) ?: @"0";

    NSMutableArray *vehicles = [NSMutableArray array];
    id arr = sess[@"vehicles"];
    if ([arr isKindOfClass:[NSArray class]]) {
        for (id node in (NSArray *)arr) {
            if (![node isKindOfClass:[NSDictionary class]]) continue;
            NSDictionary *v = node;
            NSString *vin = HJStr(v[@"vin"]) ?: @"";
            if (!vin.length) continue;
            NSString *name = HJStr(v[@"standardName"]) ?: vin;
            NSString *vid = HJStr(v[@"vehicleId"]) ?: vin;
            NSString *lic = HJStr(v[@"licensenum"]) ?: @"";
            [vehicles addObject:@{@"id": vid, @"name": name, @"vin": vin, @"series": lic}];
        }
    }
    self.vehicles = vehicles;

    [self writeJSON:self.session name:@"session.json"];
    [self log:@"导入会话备份" detail:[NSString stringWithFormat:@"accessToken=%@ sdkToken=%@ userId=%@ vin=%@ 车辆=%lu",
                                     [self.session[@"accessToken"] length] ? @"有" : @"无",
                                     [self.session[@"sdkToken"] length] ? @"有" : @"无",
                                     HJStr(self.session[@"userId"]) ?: @"",
                                     HJStr(self.session[@"vin"]) ?: @"",
                                     (unsigned long)vehicles.count]];
    return nil;
}

- (NSString *)profileJSON {
    NSData *d = [NSJSONSerialization dataWithJSONObject:self.profile
                                                options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys
                                                  error:nil];
    return d ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] : @"{}";
}

- (NSString *)saveProfileJSON:(NSString *)text {
    NSData *d = [text dataUsingEncoding:NSUTF8StringEncoding];
    id obj = d ? [NSJSONSerialization JSONObjectWithData:d options:NSJSONReadingMutableContainers error:nil] : nil;
    if (![obj isKindOfClass:[NSDictionary class]]) return @"JSON 解析失败，先用「重置」拿回完整结构";
    self.profile = [obj mutableCopy];
    [self writeJSON:self.profile name:@"profile.json"];
    return @"已保存";
}

@end