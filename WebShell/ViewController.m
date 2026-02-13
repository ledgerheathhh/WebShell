//
//  ViewController.m
//  WebShell
//
//  Created by Ledger Heath on 2024/10/15.
//

#import "ViewController.h"
#import "WebKit/WebKit.h"
#import "SchemeHandler.h"
#import "WKWebViewJavascriptBridge.h"

// Constants
NSString * const kCustomURLScheme = @"QuantumLink";

@interface ViewController () <WKNavigationDelegate>

@property(nonatomic, strong) NSString *url;
@property(nonatomic, strong) UIProgressView *progressView;
@property(nonatomic, weak) WKWebView *webView;
@property(nonatomic, assign) BOOL isObservingProgress;

@end

@implementation ViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    // Do any additional setup after loading the view.
    [self.webView addSubview:self.progressView];

    // Set progress view constraints (top of screen, full width)
    [NSLayoutConstraint activateConstraints:@[
        [self.progressView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:0],
        [self.progressView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.progressView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.progressView.heightAnchor constraintEqualToConstant:2.0]
    ]];

    [self addObserve];

    // 1. Loading online webpage via http/https
//    NSURL *url = [NSURL URLWithString:@"https://www.apple.com"];
//    NSURLRequest *request = [NSURLRequest requestWithURL:url];
//    [webView loadRequest:request];

    // 2. Loading local files via File protocol
//    NSString *filePath = [[NSBundle mainBundle] pathForResource:@"index" ofType:@"html"];
//    NSURL *fileURL = [NSURL fileURLWithPath:filePath];
//    // Directory allowed for access
//    NSURL *readAccessURL = [fileURL URLByDeletingLastPathComponent];
//    // Load local HTML file
//    [webView loadFileURL:fileURL allowingReadAccessToURL:readAccessURL];

    // 3. Loading webpage via custom protocol
    NSString *urlString = [NSString stringWithFormat:@"%@://www.ledgerheath.com/index.html", kCustomURLScheme];
    NSURL *url = [NSURL URLWithString:urlString];
    NSURLRequest *request = [NSURLRequest requestWithURL:url];
    [self.webView loadRequest:request];

    WKWebViewJavascriptBridge *bridge = [[WKWebViewJavascriptBridge alloc] initWithWebView:self.webView];

    // Use weak reference to avoid retain cycle
    __weak typeof(self) weakSelf = self;

    // Register a handler
    [bridge registerHandler:@"testHandler" handler:^(NSDictionary *parameters, void (^callback)(id responseData)) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        // Handle the message from JavaScript
        NSLog(@"Received message: %@", parameters);
        // Send response back to JavaScript
        callback(@{@"status": @"success"});
    }];

    // Call JavaScript handler
    [bridge callHandler:@"jsHandler" data:@{@"key": @"value"} callback:^(id responseData) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        NSLog(@"Got response: %@", responseData);
    }];

    /**
     The JavaScript side remains exactly the same as before. You can use it like this:

     WKWebViewJavascriptBridge.registerHandler('jsHandler', function(data, callback) {
         console.log('Received message from iOS:', data);
         callback({status: 'success'});
     });

     WKWebViewJavascriptBridge.callHandler('testHandler', {key: 'value'}, function(response) {
         console.log('Got response from iOS:', response);
     });
     */
}

// Called when page starts loading
- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:(WKNavigation *)navigation {
    NSLog(@"Page loading started");
}

// Called when page finishes loading
- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    NSLog(@"Page loading completed");
}

// Called when page loading fails
- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    NSLog(@"Page loading failed: %@", error.localizedDescription);
}

#pragma mark - Add Observers
- (void)addObserve{
    // Prevent duplicate observer registration
    if (self.isObservingProgress) {
        return;
    }

    if (self.webView) {
        [self.webView addObserver:self forKeyPath:@"estimatedProgress" options:NSKeyValueObservingOptionNew context:nil];
        self.isObservingProgress = YES;
    }
}

- (void)removeObserve{
    // Only remove observer if it was registered
    if (self.isObservingProgress && self.webView) {
        @try {
            [self.webView removeObserver:self forKeyPath:@"estimatedProgress"];
            self.isObservingProgress = NO;
        } @catch (NSException *exception) {
            NSLog(@"Error removing observer: %@", exception.reason);
        }
    }
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {

    if (object == self.webView) {
        if ([keyPath isEqualToString:@"estimatedProgress"]) {// Progress bar
            [self.progressView setAlpha:1.0f];
            [self.progressView setProgress:self.webView.estimatedProgress animated:YES];

            if(self.webView.estimatedProgress >= 1.0f) {

                [UIView animateWithDuration:0.3 delay:0.3 options:UIViewAnimationOptionCurveEaseOut animations:^{
                    [self.progressView setAlpha:0.0f];
                } completion:^(BOOL finished) {
                    [self.progressView setProgress:0.0f animated:NO];
                }];
            }
        }
    }
}

- (WKWebView *)webView {
    if (!_webView) {
        WKWebViewConfiguration *wkWebConfig = [[WKWebViewConfiguration alloc] init];
        if (@available(iOS 11.0, *)) {
            [wkWebConfig setURLSchemeHandler:SchemeHandler.new forURLScheme:kCustomURLScheme];
        }

        // Create WKWebView
        WKWebView *webView = [[WKWebView alloc] initWithFrame:self.view.bounds configuration:wkWebConfig];
        webView.navigationDelegate = self;
        [self.view addSubview:webView];

        // Disable automatically generated constraints
        webView.translatesAutoresizingMaskIntoConstraints = NO;

        // Set constraints to use the entire screen
        [NSLayoutConstraint activateConstraints:@[
            [webView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
            [webView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
            [webView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
            [webView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
        ]];

        // Assign to weak property (view retains it via addSubview)
        _webView = webView;
    }
    return _webView;
}

// Progress bar
- (UIProgressView *)progressView {
    if (!_progressView) {
        _progressView = [[UIProgressView alloc] init];
        _progressView.tintColor = [UIColor blueColor];
        _progressView.trackTintColor = [UIColor whiteColor];

        // Disable autoresizing mask to use Auto Layout
        _progressView.translatesAutoresizingMaskIntoConstraints = NO;
    }
    return _progressView;
}

- (void)dealloc{
    NSLog(@"ViewController dealloc called");

    // Remove KVO observer first
    [self removeObserve];

    // Clean up WebView delegates safely
    if (_webView) {
        _webView.UIDelegate = nil;
        _webView.navigationDelegate = nil;
        _webView.scrollView.delegate = nil;

        // Stop HTML5 audio playback
        [_webView evaluateJavaScript:@"" completionHandler:^(id _Nullable response, NSError * _Nullable error) {
            if (error) {
                NSLog(@"Error stopping audio: %@", error.localizedDescription);
            }
        }];
    }
}
@end
