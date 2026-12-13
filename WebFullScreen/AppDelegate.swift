//
//  AppDelegate.swift
//  WebFullScreen
//
//  一个极简的"全屏网页"壳子：
//  启动后自动全屏打开设定好的网址，前台时不让屏幕休眠。
//  兼容 iOS 12.0 及以上。
//

import UIKit

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {

        window = UIWindow(frame: UIScreen.main.bounds)
        window?.backgroundColor = UIColor.black
        window?.rootViewController = ViewController()
        window?.makeKeyAndVisible()

        return true
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        // 退到后台就不用再拦着系统休眠了，关掉，省电。
        UIApplication.shared.isIdleTimerDisabled = false
    }
}
