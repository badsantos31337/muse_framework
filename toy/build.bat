@echo off
for /f "usebackq delims=" %%i in (`"%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -property installationPath`) do set VS=%%i
call "%VS%\VC\Auxiliary\Build\vcvarsall.bat" %1 || exit /b 1
cl 2>&1 | findstr Version
cmake -S toy -B build -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_CXX_COMPILER=cl.exe -DCMAKE_CXX_COMPILER_LAUNCHER=ccache || exit /b 1
cmake --build build || exit /b 1
build\toy.exe || exit /b 1
build\toy.exe x > asan.txt 2>&1
type asan.txt
exit /b 0
