import com.android.build.api.variant.LibraryAndroidComponentsExtension
import java.security.MessageDigest
import org.gradle.api.artifacts.component.ModuleComponentSelector

// Replace the Flutter SDK's bundled basic AAR for *both* plugin compilation and
// the app runtime. Do not overlay two RWFit implementations on the classpath.
val rwfitVendorRepo = rootProject.file("vendor/rwfit/maven")
val rwfitNordicAar = rwfitVendorRepo.resolve(
    "kr/picnique/vendor/rwfit-nordic/2.261022/rwfit-nordic-2.261022.aar",
)
check(MessageDigest.getInstance("SHA-256").digest(rwfitNordicAar.readBytes())
    .joinToString("") { "%02x".format(it) } ==
    "c483d70039b3ebdac974702f58948fa9d887efada6c41c46e8f81bec2b2d2d13") {
    "The approved RWFit Nordic AAR is missing or has changed."
}
allprojects {
    configurations.configureEach {
        resolutionStrategy.dependencySubstitution {
            all {
                val req = requested as? ModuleComponentSelector
                if (req?.group == "com.rwfit" && req.module == "blesdk-rwfit") {
                    check(req.version == "2.261012") { "Re-audit the native RWFit SDK before updating the plugin" }
                    useTarget("kr.picnique.vendor:rwfit-nordic:2.261022", "One official RW + Nordic OTA SDK")
                }
            }
        }
    }
    repositories {
        google()
        mavenCentral()
        exclusiveContent {
            forRepository { maven { url = uri(rwfitVendorRepo) } }
            filter { includeModule("kr.picnique.vendor", "rwfit-nordic") }
        }
        flatDir {
            dirs("${rootProject.projectDir}/app/libs")
        }
    }
}

// The upstream Java bridge declares compileSdk 35. Its replacement AAR
// publishes minCompileSdk 37; raise this module only, without changing pub cache.
project(":rwfit_ble") {
    plugins.withId("com.android.library") {
        extensions.getByType<LibraryAndroidComponentsExtension>().finalizeDsl {
            it.compileSdk = 37
        }
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
