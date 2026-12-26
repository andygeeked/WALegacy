// Copyright (c) 2026 AndyOldTech (andygeeked). All Rights Reserved.
#import <UIKit/UIKit.h>

@interface SettingsViewController : UITableViewController
@end

@interface ProfileViewController : UITableViewController
@end

@interface StatusViewController : UITableViewController
@end

@interface WACustomizeViewController : UIViewController
@end

// The list of starred messages (also opened from the iPad side rail).
UIViewController *WAMakeStarredViewController(void);
