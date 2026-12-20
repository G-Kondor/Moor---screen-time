#!/usr/bin/env python3
"""Regenerates Moor.xcodeproj. Only needed when targets change; new files are picked up by folder."""
import hashlib, os, plistlib
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEAM, BASE = "595EKYS652", "com.gergokondor.moor"
uid = lambda s: hashlib.md5(s.encode()).hexdigest()[:24].upper()
EXT = {
    "MoorMonitor": ("NSExtension", "com.apple.deviceactivity.monitor-extension", "Monitor"),
    "MoorShield": ("NSExtension", "com.apple.ManagedSettingsUI.shield-configuration-service", "ShieldConfigurationProvider"),
    "MoorShieldAction": ("NSExtension", "com.apple.ManagedSettings.shield-action-service", "ShieldActionHandler"),
    "MoorReport": ("EX", "com.apple.deviceactivityui.report-extension", None),
}
objs = {}
def add(key, isa, **kw):
    objs[uid(key)] = {"isa": isa, **kw}
    return uid(key)

ent = {"com.apple.developer.family-controls": True,
       "com.apple.security.application-groups": ["group." + BASE]}
plistlib.dump(ent, open(f"{ROOT}/Config/Moor.entitlements", "wb"))
# Only the app reads the list of installed apps.
plistlib.dump({**ent, "com.apple.developer.family-controls.app-and-website-usage": True},
              open(f"{ROOT}/Config/MoorApp.entitlements", "wb"))
for name, (kind, point, cls) in EXT.items():
    body = {"EXAppExtensionAttributes": {"EXExtensionPointIdentifier": point}} if kind == "EX" else \
        {"NSExtension": {"NSExtensionPointIdentifier": point, "NSExtensionPrincipalClass": f"$(PRODUCT_MODULE_NAME).{cls}"}}
    plistlib.dump(body, open(f"{ROOT}/Config/{name}-Info.plist", "wb"))

def configs(key, common, debug=None, release=None):
    d = add(key + "D", "XCBuildConfiguration", name="Debug", buildSettings={**common, **(debug or {})})
    r = add(key + "R", "XCBuildConfiguration", name="Release", buildSettings={**common, **(release or {})})
    return add(key + "CL", "XCConfigurationList", buildConfigurations=[d, r], defaultConfigurationName="Release")

folders = {n: add("dir" + n, "PBXFileSystemSynchronizedRootGroup", path=n, sourceTree="<group>")
           for n in ["Shared", "Moor", *EXT, "MoorTests"]}
config_files = [add("cfg" + f, "PBXFileReference", path=f, sourceTree="<group>",
                    lastKnownFileType="text.plist.entitlements" if f.endswith("entitlements") else "text.plist.xml")
                for f in sorted(os.listdir(f"{ROOT}/Config")) if not f.startswith(".")]
config_group = add("cfg", "PBXGroup", path="Config", sourceTree="<group>", children=config_files)

shared = {"CODE_SIGN_STYLE": "Automatic", "DEVELOPMENT_TEAM": TEAM, "CURRENT_PROJECT_VERSION": "1",
          "MARKETING_VERSION": "1.0", "GENERATE_INFOPLIST_FILE": "YES", "PRODUCT_NAME": "$(TARGET_NAME)",
          "SWIFT_VERSION": "5.0", "TARGETED_DEVICE_FAMILY": "1"}
products, targets = [], []

def target(name, ptype, ext, settings, dirs, phases=(), deps=()):
    product = add("prod" + name, "PBXFileReference", path=f"{name}.{ext}", sourceTree="BUILT_PRODUCTS_DIR",
                  includeInIndex=0, explicitFileType={"app": "wrapper.application", "xctest": "wrapper.cfbundle"}.get(
                      ext, "wrapper.extensionkit-extension" if name == "MoorReport" else "wrapper.app-extension"))
    products.append(product)
    base = [add(p + name, f"PBX{p}BuildPhase", buildActionMask=2147483647, files=[], runOnlyForDeploymentPostprocessing=0)
            for p in ("Sources", "Frameworks", "Resources")]
    t = add(name, "PBXNativeTarget", name=name, productName=name, productType=ptype, productReference=product,
            buildConfigurationList=configs("conf" + name, {**shared, **settings}), buildPhases=base + list(phases),
            buildRules=[], dependencies=list(deps), fileSystemSynchronizedGroups=[folders[d] for d in dirs])
    targets.append(t)
    return t

def depend(on):
    proxy = add("proxy" + on, "PBXContainerItemProxy", containerPortal=uid("project"), proxyType=1,
                remoteGlobalIDString=uid(on), remoteInfo=on)
    return add("dep" + on, "PBXTargetDependency", target=uid(on), targetProxy=proxy)

def embed(name, files, spec, path):
    items = [add("embed" + f, "PBXBuildFile", fileRef=uid("prod" + f), settings={"ATTRIBUTES": ["RemoveHeadersOnCopy"]}) for f in files]
    return add(name, "PBXCopyFilesBuildPhase", name=name, buildActionMask=2147483647, dstPath=path,
               dstSubfolderSpec=spec, files=items, runOnlyForDeploymentPostprocessing=0)

app = {"PRODUCT_BUNDLE_IDENTIFIER": BASE, "CODE_SIGN_ENTITLEMENTS": "Config/MoorApp.entitlements",
       "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon", "INFOPLIST_KEY_CFBundleDisplayName": "Moor",
       "INFOPLIST_KEY_UILaunchStoryboardName": "LaunchScreen", "INFOPLIST_KEY_UIUserInterfaceStyle": "Dark",
       "INFOPLIST_KEY_UIApplicationSceneManifest_Generation": "YES",
       "INFOPLIST_KEY_UISupportedInterfaceOrientations": "UIInterfaceOrientationPortrait",
       "INFOPLIST_KEY_ITSAppUsesNonExemptEncryption": "NO",
       "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"]}
target("Moor", "com.apple.product-type.application", "app", app, ["Moor", "Shared"],
       [embed("Embed Foundation Extensions", [n for n in EXT if n != "MoorReport"], 13, ""),
        embed("Embed ExtensionKit Extensions", ["MoorReport"], 16, "$(EXTENSIONS_FOLDER_PATH)")],
       [depend(n) for n in EXT])
for n in EXT:
    target(n, "com.apple.product-type." + ("extensionkit-extension" if n == "MoorReport" else "app-extension"), "appex",
           {"PRODUCT_BUNDLE_IDENTIFIER": f"{BASE}.{n[4:].lower()}", "CODE_SIGN_ENTITLEMENTS": "Config/Moor.entitlements",
            "INFOPLIST_FILE": f"Config/{n}-Info.plist", "INFOPLIST_KEY_CFBundleDisplayName": "Moor", "SKIP_INSTALL": "YES",
            "APPLICATION_EXTENSION_API_ONLY": "YES",
            "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks", "@executable_path/../../Frameworks"]},
           [n, "Shared"])
target("MoorTests", "com.apple.product-type.bundle.unit-test", "xctest",
       {"PRODUCT_BUNDLE_IDENTIFIER": BASE + ".tests", "BUNDLE_LOADER": "$(TEST_HOST)",
        "TEST_HOST": "$(BUILT_PRODUCTS_DIR)/Moor.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/Moor"},
       ["MoorTests"], deps=[depend("Moor")])

prod_group = add("products", "PBXGroup", name="Products", sourceTree="<group>", children=products)
main = add("main", "PBXGroup", sourceTree="<group>", children=[*folders.values(), config_group, prod_group])
common = {"SDKROOT": "iphoneos", "IPHONEOS_DEPLOYMENT_TARGET": "26.0", "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
          "CLANG_ENABLE_MODULES": "YES", "SWIFT_EMIT_LOC_STRINGS": "NO"}
add("project", "PBXProject", attributes={"BuildIndependentTargetsInParallel": 1, "LastUpgradeCheck": 2700},
    buildConfigurationList=configs("confproject", common,
        {"ONLY_ACTIVE_ARCH": "YES", "ENABLE_TESTABILITY": "YES", "SWIFT_OPTIMIZATION_LEVEL": "-Onone", "DEBUG_INFORMATION_FORMAT": "dwarf",
         "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG $(inherited)", "GCC_OPTIMIZATION_LEVEL": "0"},
        {"SWIFT_COMPILATION_MODE": "wholemodule", "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym", "VALIDATE_PRODUCT": "YES"}),
    developmentRegion="en", hasScannedForEncodings=0, knownRegions=["en", "hu", "Base"], mainGroup=main,
    preferredProjectObjectVersion=77, productRefGroup=prod_group, projectDirPath="", projectRoot="", targets=targets)

def out(v, d=0):
    t = "\t" * d
    if isinstance(v, dict):
        return "{\n" + "".join(f"{t}\t{out(k)} = {out(x, d + 1)};\n" for k, x in v.items()) + t + "}"
    if isinstance(v, list):
        return "(\n" + "".join(f"{t}\t{out(x, d + 1)},\n" for x in v) + t + ")"
    s = str(v)
    return s if s and all(c.isalnum() or c in "._/" for c in s) else '"' + s.replace('"', '\\"') + '"'

P = f"{ROOT}/Moor.xcodeproj"
os.makedirs(P + "/xcshareddata/xcschemes", exist_ok=True)
open(P + "/project.pbxproj", "w").write("// !$*UTF8*$!\n" + out(
    {"archiveVersion": 1, "classes": {}, "objectVersion": 77, "objects": objs, "rootObject": uid("project")}) + "\n")
ref = lambda n, e: (f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{uid(n)}" BuildableName="{n}.{e}" '
                    f'BlueprintName="{n}" ReferencedContainer="container:Moor.xcodeproj"/>')
open(P + "/xcshareddata/xcschemes/Moor.xcscheme", "w").write(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2700" version="1.7">
<BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries>
<BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{ref("Moor", "app")}</BuildActionEntry>
</BuildActionEntries></BuildAction>
<TestAction buildConfiguration="Debug" shouldUseLaunchSchemeArgsEnv="YES"><Testables><TestableReference skipped="NO">{ref("MoorTests", "xctest")}</TestableReference></Testables></TestAction>
<LaunchAction buildConfiguration="Debug"><BuildableProductRunnable runnableDebuggingMode="0">{ref("Moor", "app")}</BuildableProductRunnable></LaunchAction>
<ProfileAction buildConfiguration="Release"><BuildableProductRunnable runnableDebuggingMode="0">{ref("Moor", "app")}</BuildableProductRunnable></ProfileAction>
<AnalyzeAction buildConfiguration="Debug"/>
<ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
''')
