// Copyright (c) 2026 AndyOldTech (andygeeked). All Rights Reserved.
#import <UIKit/UIKit.h>
#import "WAModels.h"

@interface ChatsViewController : UITableViewController
- (BOOL)archiveMode;                       // YES while the archived chats are shown
- (void)setArchiveMode:(BOOL)on;
@end

@interface CallsViewController : UITableViewController
@end

@interface ContactsViewController : UITableViewController
@property (nonatomic, copy) void (^pickHandler)(NSDictionary *contact);   // set = picker mode
@end

@interface GroupCreateViewController : UITableViewController
@end

@interface ReactionsViewController : UITableViewController
- (id)initWithMessage:(WAMessage *)m;
@end

@interface MessageInfoViewController : UITableViewController
- (id)initWithMessage:(WAMessage *)m;
@end

@interface BlockedViewController : UITableViewController
@end

@interface WABroadcastViewController : UITableViewController <UIAlertViewDelegate> { NSArray *_people; NSMutableSet *_sel; }
@end
