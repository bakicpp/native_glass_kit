Pod::Spec.new do |s|
  s.name             = 'native_glass_kit'
  s.version          = '0.1.0'
  s.summary          = 'Real iOS 26 Liquid Glass for Flutter.'
  s.description      = 'Native UIGlassEffect surfaces and UIKit controls for Flutter, with a frosted Flutter fallback everywhere else.'
  s.homepage         = 'https://pub.dev/packages/native_glass_kit'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = 'native_glass_kit authors'
  s.source           = { :path => '.' }
  s.source_files     = 'native_glass_kit/Sources/native_glass_kit/**/*.swift'
  s.resource_bundles = { 'native_glass_kit_privacy' => ['native_glass_kit/Sources/native_glass_kit/PrivacyInfo.xcprivacy'] }
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.9'
end
