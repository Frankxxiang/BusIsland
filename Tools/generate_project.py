#!/usr/bin/env python3
"""Generate a checked-in Xcode project without requiring XcodeGen or CocoaPods."""
from pathlib import Path
import hashlib
import plistlib

ROOT = Path(__file__).resolve().parents[1]
objects = {}


def uid(name):
    return hashlib.sha1(name.encode()).hexdigest()[:24].upper()


def add(key_name, isa, **fields):
    key = uid(key_name)
    objects[key] = dict(isa=isa, **fields)
    return key


def serialize(value, depth=0):
    import json
    tab = "\t" * depth
    if isinstance(value, dict):
        return "{\n" + "".join(f"{tab}\t{serialize(k)} = {serialize(v, depth + 1)};\n" for k, v in value.items()) + tab + "}"
    if isinstance(value, list):
        return "(" + ", ".join(serialize(v, depth + 1) for v in value) + ")"
    return json.dumps(str(value))


def plist(name, data):
    path = ROOT / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(plistlib.dumps(data, sort_keys=False))


def file_ref(path):
    ext = Path(path).suffix
    kind = {".swift": "sourcecode.swift", ".json": "text.json", ".plist": "text.plist.xml", ".xcprivacy": "text.plist.xml", ".xcassets": "folder.assetcatalog", ".entitlements": "text.plist.entitlements"}.get(ext, "text")
    return add("file:" + path, "PBXFileReference", lastKnownFileType=kind, path=path, sourceTree="<group>")


app_files = [str(p.relative_to(ROOT)) for p in sorted((ROOT / "App").glob("*.swift"))]
core_files = [str(p.relative_to(ROOT)) for p in sorted((ROOT / "Sources/TransitCore").glob("*.swift"))]
shared = ["Shared/BusActivityAttributes.swift"]
widget_files = ["LiveActivity/BusIslandWidget.swift"]
resources = ["Resources/catalog.json", "App/Assets.xcassets", "Config/PrivacyInfo.xcprivacy"]
all_paths = app_files + core_files + shared + widget_files + resources + ["Config/App-Info.plist", "Config/Widget-Info.plist", "Config/Push.entitlements", "README.md"]
refs = {p: file_ref(p) for p in all_paths}
app_product = add("app-product", "PBXFileReference", explicitFileType="wrapper.application", includeInIndex="0", path="Bus Island.app", sourceTree="BUILT_PRODUCTS_DIR")
widget_product = add("widget-product", "PBXFileReference", explicitFileType="wrapper.app-extension", includeInIndex="0", path="BusIslandLiveActivity.appex", sourceTree="BUILT_PRODUCTS_DIR")
products = add("products", "PBXGroup", children=[app_product, widget_product], name="Products", sourceTree="<group>")
group = add("root", "PBXGroup", children=list(refs.values()) + [products], sourceTree="<group>")


def phase(target, name, isa, paths):
    builds = [add(target + ":" + p, "PBXBuildFile", fileRef=refs[p]) for p in paths]
    return add(target + ":" + name, isa, buildActionMask="2147483647", files=builds, runOnlyForDeploymentPostprocessing="0")


def configurations(name, extension=False, project=False):
    configs = []
    for config in ["Debug", "Release", "Push Debug"]:
        debug = config != "Release"
        if project:
            settings = {
                "BUNDLE_IDENTIFIER_PREFIX": "com.example", "CLANG_ENABLE_MODULES": "YES",
                "SWIFT_VERSION": "5.0", "IPHONEOS_DEPLOYMENT_TARGET": "17.0", "SDKROOT": "iphoneos",
                "DEBUG_INFORMATION_FORMAT": "dwarf" if debug else "dwarf-with-dsym",
                "SWIFT_OPTIMIZATION_LEVEL": "-Onone" if debug else "-O",
                "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG $(inherited)" if debug else "$(inherited)",
                "ENABLE_TESTABILITY": "YES" if debug else "NO", "ONLY_ACTIVE_ARCH": "YES" if debug else "NO",
            }
        else:
            settings = {
                "CODE_SIGN_STYLE": "Automatic", "DEVELOPMENT_TEAM": "",
                "PRODUCT_NAME": "BusIslandLiveActivity" if extension else "Bus Island",
                "PRODUCT_MODULE_NAME": "BusIslandLiveActivity" if extension else "BusIsland",
                "PRODUCT_BUNDLE_IDENTIFIER": "$(BUNDLE_IDENTIFIER_PREFIX).BusIsland" + (".LiveActivity" if extension else ""),
                "MARKETING_VERSION": "1.0", "CURRENT_PROJECT_VERSION": "1", "TARGETED_DEVICE_FAMILY": "1",
                "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator", "SUPPORTS_MACCATALYST": "NO",
                "GENERATE_INFOPLIST_FILE": "NO", "INFOPLIST_FILE": "Config/Widget-Info.plist" if extension else "Config/App-Info.plist",
                "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"] + (["@executable_path/../../Frameworks"] if extension else []),
                "SWIFT_EMIT_LOC_STRINGS": "YES",
            }
            if extension:
                settings.update(SKIP_INSTALL="YES", APPLICATION_EXTENSION_API_ONLY="YES")
            else:
                settings["ASSETCATALOG_COMPILER_APPICON_NAME"] = "AppIcon"
                if config == "Push Debug": settings["CODE_SIGN_ENTITLEMENTS"] = "Config/Push.entitlements"
        configs.append(add(name + ":config:" + config, "XCBuildConfiguration", name=config, buildSettings=settings))
    return add(name + ":configs", "XCConfigurationList", buildConfigurations=configs, defaultConfigurationIsVisible="0", defaultConfigurationName="Debug")


app_sources = phase("app", "Sources", "PBXSourcesBuildPhase", app_files + core_files + shared)
app_resources = phase("app", "Resources", "PBXResourcesBuildPhase", resources)
app_frameworks = phase("app", "Frameworks", "PBXFrameworksBuildPhase", [])
widget_sources = phase("widget", "Sources", "PBXSourcesBuildPhase", widget_files + shared)
widget_resources = phase("widget", "Resources", "PBXResourcesBuildPhase", ["Config/PrivacyInfo.xcprivacy"])
widget_frameworks = phase("widget", "Frameworks", "PBXFrameworksBuildPhase", [])
embed_file = add("embed-widget", "PBXBuildFile", fileRef=widget_product, settings={"ATTRIBUTES": ["RemoveHeadersOnCopy"]})
embed = add("embed", "PBXCopyFilesBuildPhase", buildActionMask="2147483647", dstPath="", dstSubfolderSpec="13", files=[embed_file], name="Embed App Extensions", runOnlyForDeploymentPostprocessing="0")
widget_target = add("widget-target", "PBXNativeTarget", buildConfigurationList=configurations("widget", extension=True), buildPhases=[widget_sources, widget_frameworks, widget_resources], buildRules=[], dependencies=[], name="BusIslandLiveActivity", productName="BusIslandLiveActivity", productReference=widget_product, productType="com.apple.product-type.app-extension")
proxy = add("proxy", "PBXContainerItemProxy", containerPortal=uid("project"), proxyType="1", remoteGlobalIDString=widget_target, remoteInfo="BusIslandLiveActivity")
dependency = add("widget-dependency", "PBXTargetDependency", target=widget_target, targetProxy=proxy)
app_target = add("app-target", "PBXNativeTarget", buildConfigurationList=configurations("app"), buildPhases=[app_sources, app_frameworks, app_resources, embed], buildRules=[], dependencies=[dependency], name="BusIsland", productName="Bus Island", productReference=app_product, productType="com.apple.product-type.application")
project = add("project", "PBXProject", attributes={"BuildIndependentTargetsInParallel": "YES", "LastUpgradeCheck": "1600", "TargetAttributes": {app_target: {"CreatedOnToolsVersion": "16.0"}, widget_target: {"CreatedOnToolsVersion": "16.0"}}}, buildConfigurationList=configurations("project", project=True), compatibilityVersion="Xcode 14.0", developmentRegion="en", hasScannedForEncodings="0", knownRegions=["en", "Base"], mainGroup=group, productRefGroup=products, projectDirPath="", projectRoot="", targets=[app_target, widget_target])
project_path = ROOT / "BusIsland.xcodeproj"
project_path.mkdir(exist_ok=True)
(project_path / "project.pbxproj").write_text("// !$*UTF8*$!\n" + serialize({"archiveVersion": "1", "classes": {}, "objectVersion": "56", "objects": objects, "rootObject": project}) + "\n")

for name, build_config in [("BusIsland", "Debug"), ("BusIsland Push", "Push Debug")]:
    scheme = f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.7">
 <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries>
  <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">
   <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{app_target}" BuildableName="Bus Island.app" BlueprintName="BusIsland" ReferencedContainer="container:BusIsland.xcodeproj"/>
  </BuildActionEntry>
 </BuildActionEntries></BuildAction>
 <LaunchAction buildConfiguration="{build_config}" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES">
  <BuildableProductRunnable runnableDebuggingMode="0"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{app_target}" BuildableName="Bus Island.app" BlueprintName="BusIsland" ReferencedContainer="container:BusIsland.xcodeproj"/></BuildableProductRunnable>
 </LaunchAction>
 <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{app_target}" BuildableName="Bus Island.app" BlueprintName="BusIsland" ReferencedContainer="container:BusIsland.xcodeproj"/></BuildableProductRunnable></ProfileAction>
 <AnalyzeAction buildConfiguration="Debug"/>
 <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>'''
    path = project_path / "xcshareddata/xcschemes" / (name + ".xcscheme")
    path.parent.mkdir(parents=True, exist_ok=True); path.write_text(scheme)

base_info = {"CFBundleDevelopmentRegion": "$(DEVELOPMENT_LANGUAGE)", "CFBundleExecutable": "$(EXECUTABLE_NAME)", "CFBundleIdentifier": "$(PRODUCT_BUNDLE_IDENTIFIER)", "CFBundleInfoDictionaryVersion": "6.0", "CFBundleName": "$(PRODUCT_NAME)", "CFBundleShortVersionString": "$(MARKETING_VERSION)", "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)"}
plist("Config/App-Info.plist", dict(base_info, CFBundlePackageType="APPL", CFBundleDisplayName="Bus Island", LSRequiresIPhoneOS=True, NSSupportsLiveActivities=True, UILaunchScreen={}, UISupportedInterfaceOrientations=["UIInterfaceOrientationPortrait"], UIApplicationSceneManifest={"UIApplicationSupportsMultipleScenes": False}, CFBundleURLTypes=[{"CFBundleURLName": "BusIsland", "CFBundleURLSchemes": ["busisland"]}]))
plist("Config/Widget-Info.plist", dict(base_info, CFBundlePackageType="XPC!", CFBundleDisplayName="Bus Island", NSExtension={"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"}))
plist("Config/Push.entitlements", {"aps-environment": "development"})
plist("Config/PrivacyInfo.xcprivacy", {"NSPrivacyTracking": False, "NSPrivacyCollectedDataTypes": [], "NSPrivacyAccessedAPITypes": [{"NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryUserDefaults", "NSPrivacyAccessedAPITypeReasons": ["CA92.1"]}]})
print("Generated BusIsland.xcodeproj with local and push-enabled schemes.")
