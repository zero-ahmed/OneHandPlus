#import "OHORootListController.h"
#import "../OHOCompat.h"
#import <Preferences/PSSpecifier.h>
#import <objc/runtime.h>
#import <rootless.h>
#import <spawn.h>

static NSString *const kOHOPrefsSuite = @"com.zeroahmed.onehandplus";
static NSString *const kOHOReloadNotification = @"com.zeroahmed.onehandplus/reloadPrefs";

@interface LSApplicationProxy : NSObject
- (NSString *)applicationIdentifier;
- (NSString *)localizedName;
- (NSString *)applicationType;
@end

@interface LSApplicationWorkspace : NSObject
+ (instancetype)defaultWorkspace;
- (NSArray<LSApplicationProxy *> *)allInstalledApplications;
@end

@interface UIImage (OHOPrivateIcon)
+ (instancetype)_applicationIconImageForBundleIdentifier:(NSString *)bundleIdentifier format:(int)format scale:(double)scale;
@end

@interface OHOAppPickerController : UITableViewController <UISearchResultsUpdating>
@property (nonatomic, copy) NSString *prefKey;
@property (nonatomic, copy) NSString *selectedBundleID;
@property (nonatomic, copy) dispatch_block_t onSelect;
@property (nonatomic, strong) NSArray<NSDictionary *> *allApps;
@property (nonatomic, strong) NSArray<NSDictionary *> *filteredApps;
@end

@implementation OHOAppPickerController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Select App";

    UISearchController *search = [[UISearchController alloc] initWithSearchResultsController:nil];
    search.searchResultsUpdater = self;
    if (@available(iOS 9.1, *)) {
        search.obscuresBackgroundDuringPresentation = NO;
    }
    if (@available(iOS 11.0, *)) {
        self.navigationItem.searchController = search;
    } else {
        [search.searchBar sizeToFit];
        self.tableView.tableHeaderView = search.searchBar;
    }
    self.definesPresentationContext = YES;

    NSMutableArray *list = [NSMutableArray array];
    Class wsCls = objc_getClass("LSApplicationWorkspace");
    if (wsCls && [wsCls respondsToSelector:@selector(defaultWorkspace)]) {
        id ws = [wsCls defaultWorkspace];
        for (LSApplicationProxy *app in [ws allInstalledApplications]) {
            NSString *bid = [app applicationIdentifier];
            NSString *name = [app localizedName];
            NSString *type = [app applicationType];
            if (!bid.length || !name.length) continue;
            if ([type isEqualToString:@"Hidden"] || [type isEqualToString:@"Internal"]) continue;
            [list addObject:@{@"name": name, @"bundleID": bid}];
        }
    }
    [list sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [a[@"name"] localizedCaseInsensitiveCompare:b[@"name"]];
    }];
    self.allApps = list;
    self.filteredApps = list;
}

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    NSString *q = searchController.searchBar.text;
    if (!q.length) {
        self.filteredApps = self.allApps;
    } else {
        NSPredicate *pred = [NSPredicate predicateWithFormat:@"name CONTAINS[cd] %@ OR bundleID CONTAINS[cd] %@", q, q];
        self.filteredApps = [self.allApps filteredArrayUsingPredicate:pred];
    }
    [self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.filteredApps.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"AppCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"AppCell"];
    }
    NSDictionary *item = self.filteredApps[indexPath.row];
    NSString *bid = item[@"bundleID"];
    cell.textLabel.text = item[@"name"];
    cell.detailTextLabel.text = bid;
    cell.detailTextLabel.textColor = OHOColorSecondaryLabel();
    if ([UIImage respondsToSelector:@selector(_applicationIconImageForBundleIdentifier:format:scale:)]) {
        cell.imageView.image = [UIImage _applicationIconImageForBundleIdentifier:bid format:0 scale:[UIScreen mainScreen].scale];
    }
    cell.accessoryType = [bid isEqualToString:self.selectedBundleID] ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *item = self.filteredApps[indexPath.row];
    NSString *bid = item[@"bundleID"];
    NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:kOHOPrefsSuite];
    [prefs setObject:bid forKey:self.prefKey];
    [prefs synchronize];
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)kOHOReloadNotification,
                                         NULL, NULL, YES);
    if (self.onSelect) self.onSelect();
    [self.navigationController popViewControllerAnimated:YES];
}

@end

@interface OHORootListController () <UIColorPickerViewControllerDelegate>
@end

@implementation OHORootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    UIBarButtonItem *respringBtn = [[UIBarButtonItem alloc] initWithTitle:@"Respring"
                                                                    style:UIBarButtonItemStylePlain
                                                                   target:self
                                                                   action:@selector(respring)];
    self.navigationItem.rightBarButtonItem = respringBtn;
}

- (void)pickAppForGesture:(PSSpecifier *)specifier {
    NSString *key = specifier.properties[@"appKey"] ?: @"customAppBundleID";
    NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:kOHOPrefsSuite];
    UITableViewStyle style = UITableViewStyleGrouped;
    if (@available(iOS 13.0, *)) {
        style = UITableViewStyleInsetGrouped;
    }
    OHOAppPickerController *picker = [[OHOAppPickerController alloc] initWithStyle:style];
    picker.prefKey = key;
    picker.selectedBundleID = [prefs stringForKey:key];
    __weak typeof(self) weakSelf = self;
    picker.onSelect = ^{
        [weakSelf reloadSpecifiers];
    };
    [self.navigationController pushViewController:picker animated:YES];
}

- (NSString *)selectedAppSummary:(PSSpecifier *)specifier {
    NSString *key = specifier.properties[@"appKey"];
    if (!key.length) return @"";
    NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:kOHOPrefsSuite];
    return [prefs stringForKey:key] ?: @"Not Set";
}

- (void)pickCustomColor {
    if (@available(iOS 14.0, *)) {
        UIColorPickerViewController *picker = [[UIColorPickerViewController alloc] init];
        picker.delegate = self;
        picker.supportsAlpha = NO;
        NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:kOHOPrefsSuite];
        NSString *hex = [prefs stringForKey:@"customAccentHex"] ?: @"#0B57D0";
        NSString *clean = [hex stringByReplacingOccurrencesOfString:@"#" withString:@""];
        unsigned int val = 0;
        [[NSScanner scannerWithString:clean] scanHexInt:&val];
        picker.selectedColor = [UIColor colorWithRed:((val >> 16) & 0xFF) / 255.0
                                               green:((val >> 8) & 0xFF) / 255.0
                                                blue:(val & 0xFF) / 255.0
                                               alpha:1.0];
        [self presentViewController:picker animated:YES completion:nil];
    } else {
        UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Teardrop Color"
                                                                    message:@"Choose a preset accent color"
                                                             preferredStyle:UIAlertControllerStyleActionSheet];
        NSDictionary *presets = @{
            @"Blue": @"#0B57D0",
            @"Red": @"#FF3B30",
            @"Orange": @"#FF9500",
            @"Yellow": @"#FFCC00",
            @"Green": @"#34C759",
            @"Purple": @"#AF52DE",
            @"Pink": @"#FF2D55",
            @"White": @"#FFFFFF",
            @"Black": @"#000000"
        };
        for (NSString *name in [presets.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
            NSString *hex = presets[name];
            [ac addAction:[UIAlertAction actionWithTitle:name style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:kOHOPrefsSuite];
                [prefs setObject:hex forKey:@"customAccentHex"];
                [prefs setInteger:6 forKey:@"accentStyle"];
                [prefs synchronize];
                CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                                     (__bridge CFStringRef)kOHOReloadNotification,
                                                     NULL, NULL, YES);
                [self reloadSpecifiers];
            }]];
        }
        [ac addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
        if (ac.popoverPresentationController) {
            ac.popoverPresentationController.sourceView = self.view;
            ac.popoverPresentationController.sourceRect = CGRectMake(self.view.bounds.size.width / 2.0, self.view.bounds.size.height / 2.0, 1, 1);
        }
        [self presentViewController:ac animated:YES completion:nil];
    }
}

- (void)colorPickerViewControllerDidSelectColor:(UIColorPickerViewController *)viewController API_AVAILABLE(ios(14.0)) {
    CGFloat r = 0, g = 0, b = 0, a = 1;
    [viewController.selectedColor getRed:&r green:&g blue:&b alpha:&a];
    NSString *hex = [NSString stringWithFormat:@"#%02X%02X%02X",
                     (int)round(r * 255.0), (int)round(g * 255.0), (int)round(b * 255.0)];
    NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:kOHOPrefsSuite];
    [prefs setObject:hex forKey:@"customAccentHex"];
    [prefs setInteger:6 forKey:@"accentStyle"];
    [prefs synchronize];
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)kOHOReloadNotification,
                                         NULL, NULL, YES);
    [self reloadSpecifiers];
}

- (void)resetSettings {
    NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:kOHOPrefsSuite];
    [prefs removePersistentDomainForName:kOHOPrefsSuite];
    [prefs synchronize];
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)kOHOReloadNotification,
                                         NULL, NULL, YES);
    [self reloadSpecifiers];
}

- (void)respring {
    pid_t pid;
    const char *path = ROOT_PATH("/usr/bin/killall");
    const char *args[] = {"killall", "-9", "SpringBoard", NULL};
    posix_spawn(&pid, path, NULL, NULL, (char *const *)args, NULL);
}

@end
