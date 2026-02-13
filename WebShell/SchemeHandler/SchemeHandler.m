//
//  SchemeHandler.m
//  SchemeHandler
//
//  Created by Ledger Heath on 2024/10/31.
//

#import "SchemeHandler.h"

@interface SchemeHandler() <NSURLSessionDelegate>

@property(nonatomic, strong) NSCache<NSString *, NSData *> *resourceCache;
@property(nonatomic, strong) dispatch_queue_t resourceIOQueue;
@end

@implementation SchemeHandler

- (instancetype)init {
    self = [super init];
    if (self) {
        _resourceCache = [[NSCache alloc] init];
        _resourceCache.countLimit = 256;
        _resourceIOQueue = dispatch_queue_create("com.ledgerheath.webshell.schemehandler.io", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

/**
 * Handles the start of a URL scheme task
 * @param webView The WKWebView that initiated the task
 * @param urlSchemeTask The task to be handled
 */
- (void)webView:(nonnull WKWebView *)webView startURLSchemeTask:(nonnull id<WKURLSchemeTask>)urlSchemeTask {

    if (!urlSchemeTask || !urlSchemeTask.request) {
        NSLog(@"Error: Invalid URL scheme task or request");
        return;
    }

    NSURLRequest *request = urlSchemeTask.request;

    // Validate URL to prevent path traversal attacks
    if (![self isValidURL:request.URL]) {
        NSLog(@"Error: Invalid or malicious URL detected: %@", request.URL.absoluteString);
        [self handleInvalidURL:urlSchemeTask withRequest:request];
        return;
    }

    NSString *urlString = request.URL.absoluteString;
    CFAbsoluteTime startTime = CFAbsoluteTimeGetCurrent();

    // Determine file type and handle resource loading
    NSString *mimeType = [self mimeTypeForURL:request.URL];
    BOOL isSupported = [self isSupportedFileTypeForURL:request.URL];

    if (!isSupported) {
        [self handleUnsupportedFileType:urlSchemeTask withRequest:request];
        return;
    }

    dispatch_async(self.resourceIOQueue, ^{
        NSData *result = [self getCacheDataByURL:request.URL];

        if (!result) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self handleResourceNotFound:urlSchemeTask withRequest:request urlString:urlString];
            });
            return;
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            // Create response with appropriate headers
            NSData *responseData = result;
            NSDictionary *responseHeaders = @{
                @"Content-Type": mimeType,
                @"Content-Length": [NSString stringWithFormat:@"%ld", responseData.length],
                @"Access-Control-Allow-Origin": @"*"
            };

            NSHTTPURLResponse *response = [[NSHTTPURLResponse alloc] initWithURL:request.URL
                                                                      statusCode:200
                                                                     HTTPVersion:@"HTTP/1.1"
                                                                    headerFields:responseHeaders];

            // Log resource loading and timing for profiling
            double elapsedMs = (CFAbsoluteTimeGetCurrent() - startTime) * 1000.0;
            NSLog(@"Loaded resource: %@ (MIME: %@, %.2fms)", urlString, mimeType, elapsedMs);

            // Send response to WebView
            @try {
                [urlSchemeTask didReceiveResponse:response];
                [urlSchemeTask didReceiveData:responseData];
                [urlSchemeTask didFinish];
            } @catch (NSException *exception) {
                NSLog(@"Error handling URL scheme task: %@", exception.reason);
            }
        });
    });

}

/**
 * Handles stopping a URL scheme task
 * @param webView The WKWebView that initiated the task
 * @param urlSchemeTask The task to be stopped
 */
- (void)webView:(nonnull WKWebView *)webView stopURLSchemeTask:(nonnull id<WKURLSchemeTask>)urlSchemeTask { 
    // Clean up any resources associated with this task
    NSLog(@"Stopping URL scheme task: %@", urlSchemeTask.request.URL.absoluteString);
}

/**
 * Determines the MIME type for a given file path
 * @param url The resource URL
 * @return The MIME type string
 */
- (NSString *)mimeTypeForURL:(NSURL *)url {
    NSString *extension = [[url.path pathExtension] lowercaseString];
    
    // Use a dictionary for faster lookup
    static NSDictionary *mimeTypes = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        mimeTypes = @{
            @"html": @"text/html",
            @"htm": @"text/html",
            @"css": @"text/css",
            @"js": @"application/javascript",
            @"mjs": @"text/javascript",
            @"json": @"application/json",
            @"xml": @"application/xml",
            @"png": @"image/png",
            @"jpg": @"image/jpeg",
            @"jpeg": @"image/jpeg",
            @"gif": @"image/gif",
            @"svg": @"image/svg+xml",
            @"ico": @"image/x-icon",
            @"txt": @"text/plain",
            @"pdf": @"application/pdf",
            @"mp3": @"audio/mpeg",
            @"mp4": @"video/mp4",
            @"webm": @"video/webm",
            @"webp": @"image/webp",
            @"woff": @"font/woff",
            @"woff2": @"font/woff2",
            @"ttf": @"font/ttf",
            @"otf": @"font/otf",
            @"eot": @"application/vnd.ms-fontobject"
        };
    });
    
    NSString *mimeType = mimeTypes[extension];
    return mimeType ?: @"application/octet-stream";
}

/**
 * Gets cached file data based on URL
 * @param url The URL of the resource
 * @return Cached or loaded file data
 */
- (NSData *)getCacheDataByURL:(NSURL *)url {
    if (!url) {
        NSLog(@"Error: Invalid URL");
        return nil;
    }

    NSString *cacheKey = [self cacheKeyForURL:url];
    if (cacheKey.length == 0) {
        NSLog(@"Error: Invalid cache key for URL: %@", url.absoluteString);
        return nil;
    }

    NSData *memoryCachedData = [self.resourceCache objectForKey:cacheKey];
    if (memoryCachedData) {
        return memoryCachedData;
    }

    NSString *fullPath = url.path;
    NSString *fileNameWithExtension = [fullPath lastPathComponent];
    NSString *fileNameWithoutExtension = [fileNameWithExtension stringByDeletingPathExtension];
    NSString *fileExtension = [fileNameWithExtension pathExtension];
    NSString *filePath = [[NSBundle mainBundle] pathForResource:fileNameWithoutExtension ofType:fileExtension];

    if (!filePath) {
        NSLog(@"File not found: %@", fileNameWithExtension);
        return nil;
    }

    NSError *error = nil;
    NSData *cacheData = [NSData dataWithContentsOfFile:filePath options:NSDataReadingMappedIfSafe error:&error];

    if (error) {
        NSLog(@"Error reading file: %@", error.localizedDescription);
        return nil;
    }

    if (cacheData) {
        [self.resourceCache setObject:cacheData forKey:cacheKey];
    }

    return cacheData;
}
/**
 * Validates URL to prevent path traversal attacks and other security issues
 * @param url The URL to validate
 * @return YES if the URL is valid and safe, NO otherwise
 */
- (BOOL)isValidURL:(NSURL *)url {
    if (!url || !url.path) {
        return NO;
    }

    NSString *path = url.path;

    // Prevent path traversal attacks
    if ([path containsString:@".."]) {
        return NO;
    }

    // Prevent absolute path escaping
    if ([path hasPrefix:@"/.."] || [path containsString:@"/../"]) {
        return NO;
    }

    // Prevent URL-encoded path traversal
    if ([path containsString:@"%2e%2e"] || [path containsString:@"%2E%2E"]) {
        return NO;
    }

    // Validate that path is not empty
    if (path.length == 0) {
        return NO;
    }

    return YES;
}

/**
 * Checks if the file type is supported
 * @param url The URL to check
 * @return YES if the file type is supported, NO otherwise
 */
- (BOOL)isSupportedFileTypeForURL:(NSURL *)url {
    NSString *extension = [[url.path pathExtension] lowercaseString];

    // Define supported file extensions
    NSSet *supportedTypes = [NSSet setWithArray:@[
        // HTML
        @"html", @"htm",
        // CSS
        @"css",
        // JavaScript
        @"js", @"mjs",
        // Images
        @"png", @"jpg", @"jpeg", @"gif", @"svg", @"webp", @"ico",
        // Fonts
        @"woff", @"woff2", @"ttf", @"otf", @"eot",
        // Data
        @"json", @"xml", @"txt",
        // Audio/Video
        @"mp3", @"mp4", @"webm"
    ]];

    return [supportedTypes containsObject:extension];
}

- (NSString *)cacheKeyForURL:(NSURL *)url {
    if (!url || url.path.length == 0) {
        return @"";
    }
    // Use path as cache key so different query strings can reuse the same local bundle file.
    return url.path;
}

/**
 * Handles invalid or malicious URLs
 * @param urlSchemeTask The URL scheme task
 * @param request The URL request
 */
- (void)handleInvalidURL:(id<WKURLSchemeTask>)urlSchemeTask withRequest:(NSURLRequest *)request {
    NSString *errorMessage = [NSString stringWithFormat:@"Invalid or potentially malicious URL: %@", request.URL.absoluteString];
    NSLog(@"%@", errorMessage);

    NSData *errorData = [errorMessage dataUsingEncoding:NSUTF8StringEncoding];
    NSDictionary *headers = @{
        @"Content-Type": @"text/plain",
        @"Content-Length": [NSString stringWithFormat:@"%ld", errorData.length]
    };

    NSHTTPURLResponse *response = [[NSHTTPURLResponse alloc] initWithURL:request.URL
                                                              statusCode:400
                                                             HTTPVersion:@"HTTP/1.1"
                                                            headerFields:headers];

    @try {
        [urlSchemeTask didReceiveResponse:response];
        [urlSchemeTask didReceiveData:errorData];
        [urlSchemeTask didFinish];
    } @catch (NSException *exception) {
        NSLog(@"Error handling invalid URL: %@", exception.reason);
    }
}

/**
 * Handles unsupported file types
 * @param urlSchemeTask The URL scheme task
 * @param request The URL request
 */
- (void)handleUnsupportedFileType:(id<WKURLSchemeTask>)urlSchemeTask withRequest:(NSURLRequest *)request {
    NSString *errorMessage = [NSString stringWithFormat:@"Unsupported file type: %@", request.URL.absoluteString];
    NSLog(@"%@", errorMessage);

    NSData *errorData = [errorMessage dataUsingEncoding:NSUTF8StringEncoding];
    NSDictionary *headers = @{
        @"Content-Type": @"text/plain",
        @"Content-Length": [NSString stringWithFormat:@"%ld", errorData.length]
    };

    NSHTTPURLResponse *response = [[NSHTTPURLResponse alloc] initWithURL:request.URL
                                                              statusCode:415
                                                             HTTPVersion:@"HTTP/1.1"
                                                            headerFields:headers];

    @try {
        [urlSchemeTask didReceiveResponse:response];
        [urlSchemeTask didReceiveData:errorData];
        [urlSchemeTask didFinish];
    } @catch (NSException *exception) {
        NSLog(@"Error handling unsupported file type: %@", exception.reason);
    }
}

/**
 * Handles resource not found errors
 * @param urlSchemeTask The URL scheme task
 * @param request The URL request
 * @param urlString The URL string that was not found
 */
- (void)handleResourceNotFound:(id<WKURLSchemeTask>)urlSchemeTask withRequest:(NSURLRequest *)request urlString:(NSString *)urlString {
    NSString *errorMessage = [NSString stringWithFormat:@"Resource not found: %@", urlString];
    NSLog(@"%@", errorMessage);
    
    NSData *errorData = [errorMessage dataUsingEncoding:NSUTF8StringEncoding];
    NSDictionary *headers = @{
        @"Content-Type": @"text/plain",
        @"Content-Length": [NSString stringWithFormat:@"%ld", errorData.length]
    };
    
    NSHTTPURLResponse *response = [[NSHTTPURLResponse alloc] initWithURL:request.URL 
                                                              statusCode:404 
                                                             HTTPVersion:@"HTTP/1.1" 
                                                            headerFields:headers];
    
    @try {
        [urlSchemeTask didReceiveResponse:response];
        [urlSchemeTask didReceiveData:errorData];
        [urlSchemeTask didFinish];
    } @catch (NSException *exception) {
        NSLog(@"Error handling resource not found: %@", exception.reason);
    }
}
@end
