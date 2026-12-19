#include "file_associations.h"

#include <shlobj.h>
#include <windows.h>

#include <string>
#include <vector>

namespace {

constexpr wchar_t kProgId[] = L"DBLens.File";
constexpr wchar_t kFriendlyName[] = L"DB Lens File";
constexpr wchar_t kAppName[] = L"DB Lens";
constexpr wchar_t kCapabilitiesPath[] = L"Software\\DBLens\\Capabilities";

std::wstring GetExecutablePath() {
  std::vector<wchar_t> buffer(MAX_PATH);
  while (buffer.size() <= 32768) {
    const DWORD length = ::GetModuleFileNameW(
        nullptr, buffer.data(), static_cast<DWORD>(buffer.size()));
    if (length == 0) {
      return std::wstring();
    }
    if (static_cast<size_t>(length) < buffer.size()) {
      return std::wstring(buffer.data(), length);
    }
    buffer.resize(buffer.size() * 2);
  }
  return std::wstring();
}

LSTATUS OpenOrCreateRegistryKey(HKEY root,
                                const std::wstring& path,
                                HKEY* result) {
  HKEY current = root;
  bool owns_current = false;
  size_t start = 0;

  while (start < path.size()) {
    size_t end = path.find(L'\\', start);
    if (end == std::wstring::npos) {
      end = path.size();
    }
    const std::wstring part = path.substr(start, end - start);
    if (part.empty()) {
      start = end + 1;
      continue;
    }

    HKEY next = nullptr;
    const LSTATUS status = ::RegCreateKeyExW(
        current, part.c_str(), 0, nullptr, REG_OPTION_NON_VOLATILE,
        KEY_CREATE_SUB_KEY | KEY_SET_VALUE | KEY_QUERY_VALUE, nullptr, &next,
        nullptr);

    if (owns_current) {
      ::RegCloseKey(current);
    }
    if (status != ERROR_SUCCESS) {
      *result = nullptr;
      return status;
    }

    current = next;
    owns_current = true;
    start = end + 1;
  }

  if (!owns_current) {
    *result = nullptr;
    return ERROR_INVALID_PARAMETER;
  }

  *result = current;
  return ERROR_SUCCESS;
}

bool SetRegistryString(HKEY root,
                       const std::wstring& key_path,
                       const wchar_t* value_name,
                       const std::wstring& value) {
  HKEY key = nullptr;
  if (OpenOrCreateRegistryKey(root, key_path, &key) != ERROR_SUCCESS) {
    return false;
  }

  const DWORD size = static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t));
  const LSTATUS status = ::RegSetValueExW(
      key, value_name, 0, REG_SZ, reinterpret_cast<const BYTE*>(value.c_str()),
      size);
  ::RegCloseKey(key);
  return status == ERROR_SUCCESS;
}

bool IsRegisteredForExecutable(const std::wstring& exe_path) {
  HKEY key = nullptr;
  if (::RegOpenKeyExW(HKEY_CURRENT_USER, L"Software\\DBLens", 0,
                      KEY_QUERY_VALUE, &key) != ERROR_SUCCESS) {
    return false;
  }

  DWORD type = 0;
  DWORD size = 0;
  LSTATUS status = ::RegQueryValueExW(
      key, L"RegisteredExePath", nullptr, &type, nullptr, &size);
  if (status != ERROR_SUCCESS || type != REG_SZ || size == 0 ||
      size > 65536) {
    ::RegCloseKey(key);
    return false;
  }

  std::wstring registered(size / sizeof(wchar_t), L'\0');
  status = ::RegQueryValueExW(
      key, L"RegisteredExePath", nullptr, nullptr,
      reinterpret_cast<BYTE*>(registered.data()), &size);
  ::RegCloseKey(key);
  if (status != ERROR_SUCCESS) {
    return false;
  }

  while (!registered.empty() && registered.back() == L'\0') {
    registered.pop_back();
  }
  return !registered.empty() &&
         ::CompareStringOrdinal(registered.c_str(), -1, exe_path.c_str(), -1,
                                TRUE) == CSTR_EQUAL;
}

}  // namespace

void RegisterFileAssociationsIfNeeded() {
  const std::wstring exe_path = GetExecutablePath();
  if (exe_path.empty()) {
    return;
  }
  if (IsRegisteredForExecutable(exe_path)) {
    return;
  }

  const wchar_t* extensions[] = {L".db", L".sqlite", L".sqlite3", L".parquet",
                                 L".sql"};
  const std::wstring quoted_exe = L"\"" + exe_path + L"\"";
  const std::wstring prog_id_path =
      std::wstring(L"Software\\Classes\\") + kProgId;

  bool ok = true;
  ok = SetRegistryString(HKEY_CURRENT_USER, prog_id_path, nullptr,
                         kFriendlyName) &&
       ok;
  ok = SetRegistryString(HKEY_CURRENT_USER, prog_id_path, L"DefaultIcon",
                         quoted_exe + L",0") &&
       ok;
  ok = SetRegistryString(
           HKEY_CURRENT_USER,
           prog_id_path + L"\\shell\\open\\command", nullptr,
           quoted_exe + L" \"%1\"") &&
       ok;

  for (const wchar_t* extension : extensions) {
    const std::wstring open_with_path =
        std::wstring(L"Software\\Classes\\") + extension +
        L"\\OpenWithProgids";
    ok = SetRegistryString(HKEY_CURRENT_USER, open_with_path, kProgId,
                           std::wstring()) &&
         ok;
  }

  ok = SetRegistryString(HKEY_CURRENT_USER, kCapabilitiesPath,
                         L"ApplicationName", kAppName) &&
       ok;
  ok = SetRegistryString(
           HKEY_CURRENT_USER, kCapabilitiesPath, L"ApplicationDescription",
           L"View SQLite databases, Parquet files, and SQL scripts with DB "
           L"Lens.") &&
       ok;

  const std::wstring file_associations_path =
      std::wstring(kCapabilitiesPath) + L"\\FileAssociations";
  for (const wchar_t* extension : extensions) {
    ok = SetRegistryString(HKEY_CURRENT_USER, file_associations_path,
                           extension, kProgId) &&
         ok;
  }

  ok = SetRegistryString(HKEY_CURRENT_USER,
                         L"Software\\RegisteredApplications", kAppName,
                         L"Software\\DBLens\\Capabilities") &&
       ok;

  if (ok) {
    ok = SetRegistryString(HKEY_CURRENT_USER, L"Software\\DBLens",
                           L"RegisteredExePath", exe_path) &&
         ok;
  }

  if (ok) {
    ::SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_IDLIST, nullptr, nullptr);
  }
}
