# Clipboard History for macOS

Ứng dụng menu bar nhỏ gọn cho macOS, mô phỏng tính năng lịch sử clipboard kiểu **Win+V** trên Windows.

## Tính năng

- Theo dõi clipboard liên tục (giữ tối đa 50 mục gần nhất)
- Hỗ trợ cả **text** và **hình ảnh**
- Phím tắt toàn hệ thống: **Option + V** để mở bảng lịch sử
- Click vào 1 mục để dán lại ngay mục đó
- Chạy nền dạng menu bar app (icon 📋), không chiếm Dock

## Cài đặt / Build

Yêu cầu: macOS 12+, Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone <repo-url>
cd "Clipboard History App"
./build.sh
```

Script `build.sh` sẽ build bằng Swift Package Manager, đóng gói thành `ClipboardHistory.app`, ký ad-hoc, và cài vào `/Applications`.

## Cấp quyền

Lần đầu mở app, cấp quyền **Accessibility** cho ClipboardHistory tại:
System Settings → Privacy & Security → Accessibility

Sau khi cấp quyền, thoát và mở lại app một lần để quyền có hiệu lực.

## Sử dụng

- **Option + V**: mở bảng lịch sử clipboard, click để dán
- Icon 📋 trên menu bar → "Thoat" để tắt app

## Kiến trúc

App được viết hoàn toàn bằng Swift (AppKit), không phụ thuộc thư viện ngoài:

- `NSPasteboard` — theo dõi và đọc/ghi clipboard
- `CGEventTap` — bắt phím tắt toàn hệ thống (Option+V), cần quyền Accessibility
- `NSMenu` — hiển thị danh sách lịch sử
- `NSStatusItem` — icon trên menu bar

## Giấy phép

MIT
