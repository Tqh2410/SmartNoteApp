# smart_note_app

Ứng dụng ghi chú đơn giản được xây dựng bằng Flutter.

## Cấu trúc code chính

- `lib/main.dart`: chứa toàn bộ logic giao diện và xử lý dữ liệu ghi chú
	- `SmartNoteApp`: widget gốc khởi tạo `MaterialApp`
	- `Note`: lớp model cho một ghi chú (id, title, content, lastModified) với `toJson`/`fromJson`
	- `HomeScreen` (`_HomeScreenState`): màn hình danh sách ghi chú, tìm kiếm, xóa, tạo ghi chú mới
	- `NoteEditScreen` (`_NoteEditScreenState`): màn hình thêm/sửa ghi chú, tự động lưu khi quay lại

## Phần sử dụng Material Design 3 (MD3)

- Trong `SmartNoteApp.build` ở `lib/main.dart`:
	- Sử dụng `MaterialApp` với `theme: ThemeData(...)`.
	- Thiết lập `colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple)` để sinh `ColorScheme` theo phong cách MD3.
	- Bật chế độ MD3 với `useMaterial3: true`.
- Các widget sử dụng theo theme MD3:
	- `AppBar`, `FloatingActionButton`, `AlertDialog`, `TextButton`, `TextField`, `Scaffold`... đều tự động lấy style từ `ThemeData` có `useMaterial3: true` nên đang hiển thị theo Material Design 3.

Tóm lại, phần quan trọng bật MD3 nằm trong cấu hình `ThemeData` của `MaterialApp` (thuộc widget `SmartNoteApp`).

## Sơ đồ cấu trúc `main.dart`

```text
main.dart
│
├─ Import
├─ main() ─────────────────────────────┐
│                                      │
├─ SmartNoteApp (StatelessWidget)      │ Khởi động app + cấu hình MD3
│   ├─ MaterialApp                     │
│   ├─ ThemeData (ColorScheme, MD3)    │
│   └─ HomeScreen ◄────────────────────┘
│
├─ Models
│   └─ Note class
│       ├─ Thuộc tính (id, title, content, lastModified)
│       ├─ factory createNew()
│       ├─ factory fromJson()
│       └─ toJson()
│
├─ HomeScreen (StatefulWidget)
│   └─ _HomeScreenState (State)
│       ├─ Biến trạng thái (_notes, _searchQuery, _isLoading)
│       ├─ build() → UI danh sách ghi chú + tìm kiếm
│       └─ Các logic method
│           ├─ _loadNotes(), _saveNotes()
│           ├─ _filteredNotes (getter)
│           ├─ _openNewNote(), _openExistingNote()
│           ├─ _deleteNoteById()
│           ├─ _formatDateTime(), _colorForNote()
│           ├─ _buildEmptyState()
│           └─ _buildDismissibleNoteCard()
│
└─ NoteEditScreen (StatefulWidget)
	└─ _NoteEditScreenState (State)
		├─ Biến trạng thái (TextEditingController)
		├─ build() → UI chỉnh sửa ghi chú
		└─ Các logic method
			├─ _handleWillPop()
			└─ _autoSaveAndPop()
```
