// 单文件启动器：把编译期嵌入的负载释放到临时目录，运行 BattleShip.exe，
// 等它退出后再把临时目录删掉。整个程序只用 Win32 API，不链接 Qt、不依赖任何 DLL，
// 因此生成的 exe 可以拷到任意一台 Windows 上直接双击运行。
//
// 负载格式（全部小端）：
//   char   magic[8]  = "BSSFX001"
//   uint32 count              条目数
//   重复 count 次：
//     uint32 nameLen          UTF-8 相对路径长度（用 '\' 分隔）
//     char   name[nameLen]
//     uint64 size            文件字节数
//     byte   data[size]
//
// 负载以 RCDATA 资源（ID 1）的形式由 windres 编进 exe，打包脚本 build_exe.ps1 负责生成。

#include <windows.h>

#include <cstdio>
#include <cstring>
#include <cwchar>
#include <string>
#include <vector>

namespace {

constexpr int kPayloadResId = 1;
constexpr char kMagic[8] = {'B', 'S', 'S', 'F', 'X', '0', '0', '1'};

/// 主程序在负载里的相对路径。
constexpr wchar_t kMainExe[] = L"BattleShip.exe";

std::wstring tempPath()
{
    wchar_t buffer[MAX_PATH * 2] = {};
    const DWORD length = GetTempPathW(static_cast<DWORD>(sizeof(buffer) / sizeof(buffer[0])), buffer);
    std::wstring path(buffer, length);
    while (!path.empty() && (path.back() == L'\\' || path.back() == L'/'))
        path.pop_back();
    return path;
}

std::wstring joinPath(const std::wstring& base, const std::wstring& name)
{
    if (base.empty())
        return name;
    if (base.back() == L'\\')
        return base + name;
    return base + L"\\" + name;
}

/// 逐级创建目录；已存在视为成功。
bool ensureDirectory(const std::wstring& path)
{
    if (path.empty())
        return false;
    if (CreateDirectoryW(path.c_str(), nullptr) || GetLastError() == ERROR_ALREADY_EXISTS)
        return true;

    const std::size_t slash = path.find_last_of(L"\\/");
    if (slash == std::wstring::npos)
        return false;
    if (!ensureDirectory(path.substr(0, slash)))
        return false;

    return CreateDirectoryW(path.c_str(), nullptr) != 0
        || GetLastError() == ERROR_ALREADY_EXISTS;
}

void removeTree(const std::wstring& path)
{
    const std::wstring pattern = joinPath(path, L"*");
    WIN32_FIND_DATAW entry = {};
    HANDLE found = FindFirstFileW(pattern.c_str(), &entry);
    if (found != INVALID_HANDLE_VALUE) {
        do {
            const std::wstring name(entry.cFileName);
            if (name == L"." || name == L"..")
                continue;
            const std::wstring child = joinPath(path, name);
            if (entry.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
                removeTree(child);
            } else {
                SetFileAttributesW(child.c_str(), FILE_ATTRIBUTE_NORMAL);
                DeleteFileW(child.c_str());
            }
        } while (FindNextFileW(found, &entry));
        FindClose(found);
    }
    RemoveDirectoryW(path.c_str());
}

/// 从命令行里去掉 exe 自身那一段，剩下的原样转发给主程序。
std::wstring forwardedArguments()
{
    const std::wstring commandLine(GetCommandLineW());
    std::size_t i = 0;
    // 跳过可执行文件路径（可能带引号，也可能不带）。
    if (i < commandLine.size() && commandLine[i] == L'"') {
        ++i;
        while (i < commandLine.size() && commandLine[i] != L'"')
            ++i;
        if (i < commandLine.size())
            ++i;
    } else {
        while (i < commandLine.size() && commandLine[i] != L' ' && commandLine[i] != L'\t')
            ++i;
    }
    return i < commandLine.size() ? commandLine.substr(i) : std::wstring();
}

bool readPayload(std::vector<unsigned char>& payload)
{
    HRSRC resource = FindResourceW(nullptr, MAKEINTRESOURCEW(kPayloadResId), RT_RCDATA);
    if (!resource)
        return false;

    HGLOBAL loaded = LoadResource(nullptr, resource);
    if (!loaded)
        return false;

    const DWORD size = SizeofResource(nullptr, resource);
    const void* data = LockResource(loaded);
    if (!data || size == 0)
        return false;

    const auto* bytes = static_cast<const unsigned char*>(data);
    payload.assign(bytes, bytes + size);

    if (payload.size() < sizeof(kMagic) || std::memcmp(payload.data(), kMagic, sizeof(kMagic)) != 0)
        return false;

    return true;
}

void reportError(const wchar_t* message)
{
    MessageBoxW(nullptr, message, L"BattleShip", MB_ICONERROR | MB_OK);
}

} // namespace

int wmain(int argc, wchar_t** argv)
{
    std::vector<unsigned char> payload;
    if (!readPayload(payload)) {
        reportError(L"安装包已损坏：找不到内嵌的运行文件。\n请重新下载。");
        return 1;
    }

    const unsigned char* cursor = payload.data() + sizeof(kMagic);
    const unsigned char* end = payload.data() + payload.size();

    auto readU32 = [&cursor, end](UINT32& value) {
        if (static_cast<std::size_t>(end - cursor) < sizeof(value))
            return false;
        std::memcpy(&value, cursor, sizeof(value));
        cursor += sizeof(value);
        return true;
    };
    auto readU64 = [&cursor, end](UINT64& value) {
        if (static_cast<std::size_t>(end - cursor) < sizeof(value))
            return false;
        std::memcpy(&value, cursor, sizeof(value));
        cursor += sizeof(value);
        return true;
    };

    UINT32 count = 0;
    if (!readU32(count)) {
        reportError(L"安装包已损坏：文件目录读取失败。\n请重新下载。");
        return 1;
    }

    // 每次运行都用独立目录，两个实例不会互相覆盖。
    wchar_t folderName[64] = {};
    std::swprintf(folderName, sizeof(folderName) / sizeof(folderName[0]), L"BattleShip-%08lX",
                  static_cast<unsigned long>(GetTickCount() ^ GetCurrentProcessId()));
    const std::wstring targetDir = joinPath(tempPath(), folderName);

    if (!ensureDirectory(targetDir)) {
        reportError(L"无法在临时目录中解包。\n请检查 %TEMP% 是否可写。");
        return 1;
    }

    for (UINT32 i = 0; i < count; ++i) {
        UINT32 nameLength = 0;
        UINT64 fileSize = 0;
        if (!readU32(nameLength) || static_cast<std::size_t>(end - cursor) < nameLength) {
            removeTree(targetDir);
            reportError(L"安装包已损坏：文件目录不完整。\n请重新下载。");
            return 1;
        }

        std::string name(reinterpret_cast<const char*>(cursor), nameLength);
        cursor += nameLength;
        for (char& ch : name) {
            if (ch == '/')
                ch = '\\';
        }

        if (!readU64(fileSize) || static_cast<std::size_t>(end - cursor) < fileSize) {
            removeTree(targetDir);
            reportError(L"安装包已损坏：文件内容不完整。\n请重新下载。");
            return 1;
        }

        const int wideLength = MultiByteToWideChar(CP_UTF8, 0, name.c_str(),
                                                   static_cast<int>(name.size()), nullptr, 0);
        std::wstring relative(static_cast<std::size_t>(wideLength), L'\0');
        MultiByteToWideChar(CP_UTF8, 0, name.c_str(), static_cast<int>(name.size()),
                            &relative[0], wideLength);

        const std::wstring fullPath = joinPath(targetDir, relative);
        const std::size_t slash = fullPath.find_last_of(L'\\');
        if (slash != std::wstring::npos)
            ensureDirectory(fullPath.substr(0, slash));

        HANDLE file = CreateFileW(fullPath.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS,
                                  FILE_ATTRIBUTE_NORMAL, nullptr);
        if (file == INVALID_HANDLE_VALUE) {
            removeTree(targetDir);
            reportError(L"无法写入临时文件，可能是安全软件拦截。\n请重试或检查杀毒软件设置。");
            return 1;
        }

        DWORD written = 0;
        const bool ok = WriteFile(file, cursor, static_cast<DWORD>(fileSize), &written, nullptr)
            && written == fileSize;
        CloseHandle(file);
        if (!ok) {
            removeTree(targetDir);
            reportError(L"写出临时文件失败，磁盘空间可能不足。");
            return 1;
        }

        cursor += fileSize;
    }

    const std::wstring exePath = joinPath(targetDir, kMainExe);
    std::wstring commandLine = L"\"" + exePath + L"\"" + forwardedArguments();

    STARTUPINFOW startup = {};
    startup.cb = sizeof(startup);
    PROCESS_INFORMATION process = {};

    const BOOL started = CreateProcessW(exePath.c_str(), &commandLine[0], nullptr, nullptr, FALSE,
                                        0, nullptr, targetDir.c_str(), &startup, &process);
    if (!started) {
        removeTree(targetDir);
        reportError(L"启动主程序失败。\n临时文件可能被安全软件移除了。");
        return 1;
    }

    WaitForSingleObject(process.hProcess, INFINITE);

    DWORD exitCode = 0;
    GetExitCodeProcess(process.hProcess, &exitCode);
    CloseHandle(process.hThread);
    CloseHandle(process.hProcess);

    removeTree(targetDir);
    return static_cast<int>(exitCode);
}
