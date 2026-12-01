Pod::Spec.new do |s|
  s.name             = 'universal_pip'
  s.version          = '0.0.1'
  s.summary          = 'Universal Flutter Picture-in-Picture controller.'
  s.description      = <<-DESC
Universal Flutter Picture-in-Picture controller. On macOS, a video call floats
in an always-on-top window over every app and Space.
                       DESC
  s.homepage         = 'https://github.com/mo-dev/universal_pip'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Your Company' => 'email@example.com' }
  s.source           = { :path => '.' }
  s.source_files = 'universal_pip/Sources/**/*.swift'
  s.resource_bundles = {
    'universal_pip_privacy' => ['universal_pip/Sources/universal_pip/Resources/PrivacyInfo.xcprivacy']
  }
  s.dependency 'FlutterMacOS'
  s.dependency 'WebRTC-SDK'
  s.platform = :osx, '11.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version = '5.0'
end
