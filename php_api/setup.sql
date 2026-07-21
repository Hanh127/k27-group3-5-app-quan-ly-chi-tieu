-- ============================================================
-- Script tạo database cho ứng dụng Quản lý Chi tiêu
-- Import file này vào phpMyAdmin: Database > Import > chọn file này
-- ============================================================

CREATE DATABASE IF NOT EXISTS `quan_ly_chi_tieu`
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE `quan_ly_chi_tieu`;

-- Bảng người dùng
CREATE TABLE IF NOT EXISTS `users` (
  `username`   VARCHAR(100) NOT NULL PRIMARY KEY,
  `password`   VARCHAR(255) NOT NULL,
  `phone`      VARCHAR(20)  DEFAULT '',
  `email`      VARCHAR(200) DEFAULT '',
  `gender`     VARCHAR(20)  DEFAULT 'femaleLight',
  `role`       VARCHAR(20)  DEFAULT 'user',
  `created_at` DATETIME     DEFAULT CURRENT_TIMESTAMP,
  `updated_at` DATETIME     DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Bảng giao dịch
CREATE TABLE IF NOT EXISTS `transactions` (
  `id`         VARCHAR(50)  NOT NULL PRIMARY KEY,
  `username`   VARCHAR(100) NOT NULL,
  `title`      VARCHAR(255) NOT NULL,
  `amount`     DOUBLE       NOT NULL DEFAULT 0,
  `category`   VARCHAR(100) DEFAULT 'Khác',
  `date`       DATETIME     NOT NULL,
  `type`       VARCHAR(20)  DEFAULT 'expense',
  `color`      VARCHAR(20)  DEFAULT NULL,
  `created_at` DATETIME     DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (`username`) REFERENCES `users`(`username`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Bảng thông báo
CREATE TABLE IF NOT EXISTS `notifications` (
  `id`          VARCHAR(50)  NOT NULL PRIMARY KEY,
  `fromAdmin`   VARCHAR(100) NOT NULL,
  `toUsername`  VARCHAR(100) NOT NULL,
  `title`       VARCHAR(255) NOT NULL,
  `message`     TEXT         NOT NULL,
  `createdAt`   DATETIME     DEFAULT CURRENT_TIMESTAMP,
  `isRead`      TINYINT(1)   DEFAULT 0,
  FOREIGN KEY (`toUsername`) REFERENCES `users`(`username`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Tạo admin mặc định (mật khẩu: admin123)
INSERT IGNORE INTO `users` (`username`, `password`, `phone`, `email`, `gender`, `role`)
VALUES ('admin', 'admin123', '0000000000', 'admin@app.com', 'maleDark', 'admin');

-- Index để tối ưu truy vấn
CREATE INDEX IF NOT EXISTS idx_transactions_username ON transactions(username);
CREATE INDEX IF NOT EXISTS idx_notifications_to ON notifications(toUsername, isRead);
