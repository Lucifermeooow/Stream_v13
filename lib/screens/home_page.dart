Run flutter build apk --release
Upgrading build.gradle.kts
Running Gradle task 'assembleRelease'...                        
lib/screens/home_page.dart:292:34: Error: Too few positional arguments: 1 required, 0 given.
      await _camera!.switchCamera();
                                 ^
Target kernel_snapshot_program failed: Exception


FAILURE: Build failed with an exception.

* What went wrong:
Execution failed for task ':app:compileFlutterBuildRelease'.
> Process 'command '/opt/hostedtoolcache/flutter/stable-3.47.2-x64/flutter/bin/flutter'' finished with non-zero exit value 1

* Try:
> Run with --stacktrace option to get the stack trace.
> Run with --info or --debug option to get more log output.
> Run with --scan to get full insights from a Build Scan (powered by Develocity).
> Get more help at https://help.gradle.org.

BUILD FAILED in 2m 27s
Running Gradle task 'assembleRelease'...                          147.8s
Gradle task assembleRelease failed with exit code 1
Error: Process completed with exit code 1.
