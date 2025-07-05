@echo off
chcp 65001 >nul
echo.
echo ========================================
echo    WebLLM 存储位置快速访问工具
echo ========================================
echo.

set "username=%USERNAME%"
echo 当前用户: %username%
echo.

echo 选择要打开的浏览器数据文件夹:
echo.
echo [1] Chrome 数据文件夹
echo [2] Edge 数据文件夹  
echo [3] Chrome IndexedDB 文件夹
echo [4] Edge IndexedDB 文件夹
echo [5] Chrome Cache 文件夹
echo [6] Edge Cache 文件夹
echo [7] 显示所有路径
echo [0] 退出
echo.

set /p choice="请输入选择 (0-7): "

if "%choice%"=="1" (
    set "path=C:\Users\%username%\AppData\Local\Google\Chrome\User Data\Default"
    echo 正在打开 Chrome 数据文件夹...
    explorer "%path%"
) else if "%choice%"=="2" (
    set "path=C:\Users\%username%\AppData\Local\Microsoft\Edge\User Data\Default"
    echo 正在打开 Edge 数据文件夹...
    explorer "%path%"
) else if "%choice%"=="3" (
    set "path=C:\Users\%username%\AppData\Local\Google\Chrome\User Data\Default\IndexedDB"
    echo 正在打开 Chrome IndexedDB 文件夹...
    explorer "%path%"
) else if "%choice%"=="4" (
    set "path=C:\Users\%username%\AppData\Local\Microsoft\Edge\User Data\Default\IndexedDB"
    echo 正在打开 Edge IndexedDB 文件夹...
    explorer "%path%"
) else if "%choice%"=="5" (
    set "path=C:\Users\%username%\AppData\Local\Google\Chrome\User Data\Default\Cache"
    echo 正在打开 Chrome Cache 文件夹...
    explorer "%path%"
) else if "%choice%"=="6" (
    set "path=C:\Users\%username%\AppData\Local\Microsoft\Edge\User Data\Default\Cache"
    echo 正在打开 Edge Cache 文件夹...
    explorer "%path%"
) else if "%choice%"=="7" (
    echo.
    echo ========================================
    echo           所有存储路径
    echo ========================================
    echo.
    echo Chrome 数据文件夹:
    echo C:\Users\%username%\AppData\Local\Google\Chrome\User Data\Default
    echo.
    echo Edge 数据文件夹:
    echo C:\Users\%username%\AppData\Local\Microsoft\Edge\User Data\Default
    echo.
    echo Chrome IndexedDB:
    echo C:\Users\%username%\AppData\Local\Google\Chrome\User Data\Default\IndexedDB
    echo.
    echo Edge IndexedDB:
    echo C:\Users\%username%\AppData\Local\Microsoft\Edge\User Data\Default\IndexedDB
    echo.
    echo Chrome Cache:
    echo C:\Users\%username%\AppData\Local\Google\Chrome\User Data\Default\Cache
    echo.
    echo Edge Cache:
    echo C:\Users\%username%\AppData\Local\Microsoft\Edge\User Data\Default\Cache
    echo.
    echo ========================================
    echo.
    echo 在这些文件夹中查找包含以下关键词的文件/文件夹:
    echo - webllm
    echo - mlc
    echo - tvmjs
    echo.
    pause
    goto :start
) else if "%choice%"=="0" (
    echo 退出程序...
    exit /b
) else (
    echo 无效选择，请重新输入...
    echo.
    goto :start
)

echo.
echo 提示: 在打开的文件夹中查找包含以下关键词的文件夹:
echo - webllm
echo - mlc  
echo - tvmjs
echo.
echo 这些文件夹包含WebLLM的模型数据和缓存。
echo.

:ask_continue
set /p continue="是否要打开其他文件夹? (y/n): "
if /i "%continue%"=="y" goto :start
if /i "%continue%"=="yes" goto :start

echo.
echo 程序结束。
pause
exit /b

:start
goto :eof
