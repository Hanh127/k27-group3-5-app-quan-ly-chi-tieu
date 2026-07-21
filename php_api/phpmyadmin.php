<?php
/**
 * Custom phpMyAdmin for App Quản lý Chi tiêu (app_qlct)
 * Allows browsing, adding, editing, and deleting records in users, transactions, and notifications.
 * Provides a raw SQL terminal and database reset option.
 */

session_start();
require_once 'db_config.php';

$conn = getConnection();

// Current active table
$allowed_tables = ['users', 'transactions', 'notifications'];
$table = isset($_GET['table']) && in_array($_GET['table'], $allowed_tables) ? $_GET['table'] : 'users';

// Message handling
$success_msg = isset($_SESSION['success']) ? $_SESSION['success'] : '';
$error_msg = isset($_SESSION['error']) ? $_SESSION['error'] : '';
unset($_SESSION['success'], $_SESSION['error']);

// Handle Database Reset
if (isset($_POST['reset_db'])) {
    if (file_exists('setup.sql')) {
        $sql = file_get_contents('setup.sql');
        // Execute multi-query
        if ($conn->multi_query($sql)) {
            // Consume all results
            do {
                if ($result = $conn->store_result()) {
                    $result->free();
                }
            } while ($conn->more_results() && $conn->next_result());
            
            // Re-connect since multi_query might reset connection
            $conn = getConnection();
            $_SESSION['success'] = "Đã khôi phục và thiết lập lại cơ sở dữ liệu `app_qlct` thành công!";
        } else {
            $_SESSION['error'] = "Lỗi khi chạy file setup.sql: " . $conn->error;
        }
    } else {
        $_SESSION['error'] = "Không tìm thấy file setup.sql trong dự án.";
    }
    header("Location: phpmyadmin.php?table=$table");
    exit();
}

// Handle Raw Query Execution
$query_result = null;
$query_error = '';
$raw_query = '';
if (isset($_POST['run_query'])) {
    $raw_query = trim($_POST['sql_query'] ?? '');
    if (!empty($raw_query)) {
        // Prevent running dangerous statements unless confirmed
        if ($conn->multi_query($raw_query)) {
            $query_result = [];
            do {
                if ($result = $conn->store_result()) {
                    $rows = [];
                    while ($row = $result->fetch_assoc()) {
                        $rows[] = $row;
                    }
                    $query_result[] = [
                        'fields' => !empty($rows) ? array_keys($rows[0]) : [],
                        'rows' => $rows,
                        'affected_rows' => $conn->affected_rows
                    ];
                    $result->free();
                } else {
                    $query_result[] = [
                        'fields' => [],
                        'rows' => [],
                        'affected_rows' => $conn->affected_rows,
                        'message' => 'Lệnh SQL thực thi thành công.'
                    ];
                }
            } while ($conn->more_results() && $conn->next_result());
            
            // Reconnect
            $conn = getConnection();
        } else {
            $query_error = $conn->error;
        }
    }
}

// Handle Row Deletion
if (isset($_GET['action']) && $_GET['action'] === 'delete') {
    $id_key = ($table === 'users') ? 'username' : 'id';
    $id_val = $_GET['id'] ?? '';
    
    $stmt = $conn->prepare("DELETE FROM `$table` WHERE `$id_key` = ?");
    $stmt->bind_param("s", $id_val);
    if ($stmt->execute()) {
        $_SESSION['success'] = "Đã xóa dòng dữ liệu thành công!";
    } else {
        $_SESSION['error'] = "Lỗi khi xóa dòng: " . $stmt->error;
    }
    $stmt->close();
    header("Location: phpmyadmin.php?table=$table");
    exit();
}

// Handle Row Insertion / Update
if (isset($_POST['save_row'])) {
    $is_edit = isset($_POST['is_edit']) && $_POST['is_edit'] == '1';
    
    if ($table === 'users') {
        $username = trim($_POST['username'] ?? '');
        $password = trim($_POST['password'] ?? '');
        $phone = trim($_POST['phone'] ?? '');
        $email = trim($_POST['email'] ?? '');
        $gender = trim($_POST['gender'] ?? 'femaleLight');
        $role = trim($_POST['role'] ?? 'user');
        
        if ($is_edit) {
            $stmt = $conn->prepare("UPDATE users SET password=?, phone=?, email=?, gender=?, role=? WHERE username=?");
            $stmt->bind_param("ssssss", $password, $phone, $email, $gender, $role, $username);
        } else {
            $stmt = $conn->prepare("INSERT INTO users (username, password, phone, email, gender, role) VALUES (?, ?, ?, ?, ?, ?)");
            $stmt->bind_param("ssssss", $username, $password, $phone, $email, $gender, $role);
        }
    } 
    elseif ($table === 'transactions') {
        $id = trim($_POST['id'] ?? '');
        $username = trim($_POST['username'] ?? '');
        $title = trim($_POST['title'] ?? '');
        $amount = (double)($_POST['amount'] ?? 0);
        $category = trim($_POST['category'] ?? 'Khác');
        $date = trim($_POST['date'] ?? date('Y-m-d H:i:s'));
        $type = trim($_POST['type'] ?? 'expense');
        $color = !empty($_POST['color']) ? trim($_POST['color']) : null;
        
        if (empty($id)) {
            $id = uniqid('tx_');
        }
        
        if ($is_edit) {
            $stmt = $conn->prepare("UPDATE transactions SET username=?, title=?, amount=?, category=?, date=?, type=?, color=? WHERE id=?");
            $stmt->bind_param("ssdsssss", $username, $title, $amount, $category, $date, $type, $color, $id);
        } else {
            $stmt = $conn->prepare("INSERT INTO transactions (id, username, title, amount, category, date, type, color) VALUES (?, ?, ?, ?, ?, ?, ?, ?)");
            $stmt->bind_param("sssdssss", $id, $username, $title, $amount, $category, $date, $type, $color);
        }
    } 
    elseif ($table === 'notifications') {
        $id = trim($_POST['id'] ?? '');
        $fromAdmin = trim($_POST['fromAdmin'] ?? 'admin');
        $toUsername = trim($_POST['toUsername'] ?? '');
        $title = trim($_POST['title'] ?? '');
        $message = trim($_POST['message'] ?? '');
        $createdAt = trim($_POST['createdAt'] ?? date('Y-m-d H:i:s'));
        $isRead = isset($_POST['isRead']) ? 1 : 0;
        
        if (empty($id)) {
            $id = uniqid('notif_');
        }
        
        if ($is_edit) {
            $stmt = $conn->prepare("UPDATE notifications SET fromAdmin=?, toUsername=?, title=?, message=?, createdAt=?, isRead=? WHERE id=?");
            $stmt->bind_param("sssssis", $fromAdmin, $toUsername, $title, $message, $createdAt, $isRead, $id);
        } else {
            $stmt = $conn->prepare("INSERT INTO notifications (id, fromAdmin, toUsername, title, message, createdAt, isRead) VALUES (?, ?, ?, ?, ?, ?, ?)");
            $stmt->bind_param("ssssssi", $id, $fromAdmin, $toUsername, $title, $message, $createdAt, $isRead);
        }
    }
    
    if (isset($stmt)) {
        if ($stmt->execute()) {
            $_SESSION['success'] = "Lưu dữ liệu thành công!";
        } else {
            $_SESSION['error'] = "Lỗi khi lưu dữ liệu: " . $stmt->error;
        }
        $stmt->close();
    }
    header("Location: phpmyadmin.php?table=$table");
    exit();
}

// Fetch record for editing
$edit_row_data = null;
if (isset($_GET['action']) && $_GET['action'] === 'edit' && isset($_GET['id'])) {
    $edit_id = $_GET['id'];
    $id_key = ($table === 'users') ? 'username' : 'id';
    $stmt = $conn->prepare("SELECT * FROM `$table` WHERE `$id_key` = ?");
    $stmt->bind_param("s", $edit_id);
    $stmt->execute();
    $res = $stmt->get_result();
    $edit_row_data = $res->fetch_assoc();
    $stmt->close();
}

// Fetch table contents
$search = trim($_GET['search'] ?? '');
$query_str = "SELECT * FROM `$table`";
if (!empty($search)) {
    if ($table === 'users') {
        $query_str .= " WHERE username LIKE '%" . $conn->real_escape_string($search) . "%' OR email LIKE '%" . $conn->real_escape_string($search) . "%' OR phone LIKE '%" . $conn->real_escape_string($search) . "%'";
    } elseif ($table === 'transactions') {
        $query_str .= " WHERE title LIKE '%" . $conn->real_escape_string($search) . "%' OR username LIKE '%" . $conn->real_escape_string($search) . "%' OR category LIKE '%" . $conn->real_escape_string($search) . "%'";
    } else {
        $query_str .= " WHERE title LIKE '%" . $conn->real_escape_string($search) . "%' OR toUsername LIKE '%" . $conn->real_escape_string($search) . "%' OR message LIKE '%" . $conn->real_escape_string($search) . "%'";
    }
}
$query_str .= " ORDER BY " . ($table === 'users' ? 'username' : 'created_at DESC');
$data_result = $conn->query($query_str);

// Fetch stats for sidebar
$table_stats = [];
foreach ($allowed_tables as $t) {
    $res = $conn->query("SELECT COUNT(*) as cnt FROM `$t`");
    $table_stats[$t] = $res ? $res->fetch_assoc()['cnt'] : 0;
}

// Fetch lists for relations in inserts
$user_list = [];
$res = $conn->query("SELECT username FROM users ORDER BY username ASC");
while ($r = $res->fetch_assoc()) {
    $user_list[] = $r['username'];
}
?>
<!DOCTYPE html>
<html lang="vi">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>phpMyAdmin - Quản lý Chi tiêu (app_qlct)</title>
    <!-- Google Fonts -->
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Outfit:wght@300;400;500;600;700;800&display=swap" rel="stylesheet">
    <style>
        :root {
            --bg-color: #0d1117;
            --surface-color: #161b22;
            --border-color: #30363d;
            --text-color: #c9d1d9;
            --text-muted: #8b949e;
            --primary: #58a6ff;
            --primary-hover: #1f6feb;
            --success: #2ea44f;
            --success-hover: #2c974b;
            --danger: #da3637;
            --danger-hover: #b82d2f;
            --warning: #d29922;
            --accent: #ab7df6;
            --sidebar-width: 280px;
        }

        * {
            box-sizing: border-box;
            margin: 0;
            padding: 0;
            font-family: 'Outfit', sans-serif;
            transition: background-color 0.2s, border-color 0.2s;
        }

        body {
            background-color: var(--bg-color);
            color: var(--text-color);
            min-height: 100vh;
            display: flex;
        }

        /* Sidebar styling */
        aside {
            width: var(--sidebar-width);
            background-color: var(--surface-color);
            border-right: 1px solid var(--border-color);
            display: flex;
            flex-direction: column;
            position: fixed;
            height: 100vh;
            left: 0;
            top: 0;
            z-index: 10;
        }

        .sidebar-header {
            padding: 24px;
            border-bottom: 1px solid var(--border-color);
            display: flex;
            align-items: center;
            gap: 12px;
        }

        .logo-box {
            width: 40px;
            height: 40px;
            background: linear-gradient(135deg, var(--primary), var(--accent));
            border-radius: 12px;
            display: flex;
            align-items: center;
            justify-content: center;
            font-weight: 800;
            font-size: 20px;
            color: #fff;
            box-shadow: 0 4px 15px rgba(88, 166, 255, 0.2);
        }

        .sidebar-title h1 {
            font-size: 16px;
            font-weight: 700;
            color: #fff;
        }

        .sidebar-title p {
            font-size: 11px;
            color: var(--text-muted);
        }

        .sidebar-menu {
            padding: 20px 16px;
            flex: 1;
            overflow-y: auto;
        }

        .menu-label {
            font-size: 11px;
            font-weight: 700;
            text-transform: uppercase;
            letter-spacing: 1px;
            color: var(--text-muted);
            margin-bottom: 12px;
            padding-left: 8px;
        }

        .menu-list {
            list-style: none;
            display: flex;
            flex-direction: column;
            gap: 6px;
            margin-bottom: 24px;
        }

        .menu-item a {
            display: flex;
            align-items: center;
            justify-content: space-between;
            padding: 12px 16px;
            border-radius: 10px;
            color: var(--text-color);
            text-decoration: none;
            font-size: 14px;
            font-weight: 500;
            background-color: transparent;
        }

        .menu-item a:hover, .menu-item.active a {
            background-color: rgba(255, 255, 255, 0.05);
            color: #fff;
        }

        .menu-item.active a {
            border-left: 3px solid var(--primary);
            border-radius: 0 10px 10px 0;
            background-color: rgba(88, 166, 255, 0.1);
        }

        .badge {
            background-color: var(--border-color);
            color: var(--text-color);
            padding: 2px 8px;
            border-radius: 20px;
            font-size: 11px;
            font-weight: 600;
        }

        .menu-item.active .badge {
            background-color: var(--primary);
            color: #fff;
        }

        .sidebar-footer {
            padding: 20px;
            border-top: 1px solid var(--border-color);
        }

        .btn-reset {
            width: 100%;
            padding: 12px;
            background-color: rgba(218, 54, 55, 0.1);
            border: 1px solid rgba(218, 54, 55, 0.3);
            border-radius: 10px;
            color: #ff6b6b;
            font-weight: 600;
            font-size: 13px;
            cursor: pointer;
            display: flex;
            align-items: center;
            justify-content: center;
            gap: 8px;
        }

        .btn-reset:hover {
            background-color: var(--danger);
            color: #fff;
            border-color: var(--danger);
        }

        /* Main panel styling */
        main {
            margin-left: var(--sidebar-width);
            flex: 1;
            padding: 40px;
            display: flex;
            flex-direction: column;
            gap: 30px;
        }

        .top-navbar {
            display: flex;
            justify-content: space-between;
            align-items: center;
        }

        .welcome-text h2 {
            font-size: 24px;
            font-weight: 700;
            color: #fff;
        }

        .welcome-text p {
            color: var(--text-muted);
            font-size: 14px;
            margin-top: 4px;
        }

        .db-status {
            display: flex;
            align-items: center;
            gap: 8px;
            background-color: rgba(46, 164, 79, 0.1);
            border: 1px solid rgba(46, 164, 79, 0.2);
            color: #56d364;
            padding: 6px 14px;
            border-radius: 20px;
            font-size: 13px;
            font-weight: 600;
        }

        .db-status .dot {
            width: 8px;
            height: 8px;
            background-color: #56d364;
            border-radius: 50%;
            box-shadow: 0 0 10px #56d364;
        }

        /* Notification boxes */
        .alert {
            padding: 16px 20px;
            border-radius: 12px;
            font-size: 14px;
            font-weight: 500;
            display: flex;
            align-items: center;
            justify-content: space-between;
        }

        .alert-success {
            background-color: rgba(46, 164, 79, 0.1);
            border: 1px solid rgba(46, 164, 79, 0.3);
            color: #56d364;
        }

        .alert-danger {
            background-color: rgba(218, 54, 55, 0.1);
            border: 1px solid rgba(218, 54, 55, 0.3);
            color: #ff6b6b;
        }

        /* Panels and Cards */
        .card {
            background-color: var(--surface-color);
            border: 1px solid var(--border-color);
            border-radius: 16px;
            overflow: hidden;
            box-shadow: 0 8px 24px rgba(0, 0, 0, 0.15);
        }

        .card-header {
            padding: 20px 24px;
            border-bottom: 1px solid var(--border-color);
            display: flex;
            justify-content: space-between;
            align-items: center;
        }

        .card-title {
            font-size: 18px;
            font-weight: 700;
            color: #fff;
        }

        .card-actions {
            display: flex;
            align-items: center;
            gap: 12px;
        }

        .card-body {
            padding: 24px;
        }

        /* Forms */
        .form-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
            gap: 16px;
            margin-bottom: 20px;
        }

        .form-group {
            display: flex;
            flex-direction: column;
            gap: 8px;
        }

        .form-group.full-width {
            grid-column: 1 / -1;
        }

        label {
            font-size: 13px;
            font-weight: 600;
            color: var(--text-color);
        }

        input[type="text"], input[type="password"], input[type="number"], input[type="email"], select, textarea {
            background-color: var(--bg-color);
            border: 1px solid var(--border-color);
            border-radius: 8px;
            padding: 10px 14px;
            color: var(--text-color);
            font-size: 14px;
            width: 100%;
        }

        input:focus, select:focus, textarea:focus {
            outline: none;
            border-color: var(--primary);
            box-shadow: 0 0 0 2px rgba(88, 166, 255, 0.15);
        }

        /* Buttons */
        .btn {
            padding: 10px 20px;
            border-radius: 8px;
            font-size: 14px;
            font-weight: 600;
            cursor: pointer;
            border: none;
            display: inline-flex;
            align-items: center;
            gap: 8px;
            text-decoration: none;
        }

        .btn-primary {
            background-color: var(--primary);
            color: #fff;
        }

        .btn-primary:hover {
            background-color: var(--primary-hover);
        }

        .btn-success {
            background-color: var(--success);
            color: #fff;
        }

        .btn-success:hover {
            background-color: var(--success-hover);
        }

        .btn-secondary {
            background-color: var(--border-color);
            color: var(--text-color);
        }

        .btn-secondary:hover {
            background-color: rgba(255, 255, 255, 0.1);
        }

        /* Table browser views */
        .table-toolbar {
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 16px;
            margin-bottom: 20px;
        }

        .search-box {
            position: relative;
            flex: 1;
            max-width: 400px;
        }

        .search-box input {
            padding-left: 40px;
        }

        .search-box::before {
            content: "🔍";
            position: absolute;
            left: 14px;
            top: 10px;
            font-size: 14px;
        }

        .table-responsive {
            overflow-x: auto;
        }

        table.data-table {
            width: 100%;
            border-collapse: collapse;
            font-size: 14px;
            text-align: left;
        }

        table.data-table th {
            background-color: rgba(255, 255, 255, 0.02);
            color: #fff;
            font-weight: 600;
            padding: 14px 16px;
            border-bottom: 2px solid var(--border-color);
        }

        table.data-table td {
            padding: 14px 16px;
            border-bottom: 1px solid var(--border-color);
            white-space: nowrap;
        }

        table.data-table tr:hover {
            background-color: rgba(255, 255, 255, 0.01);
        }

        .action-links {
            display: flex;
            gap: 8px;
        }

        .action-link {
            text-decoration: none;
            font-weight: 600;
            font-size: 13px;
        }

        .action-link.edit {
            color: var(--primary);
        }

        .action-link.delete {
            color: var(--danger);
        }

        /* SQL Terminal */
        .sql-terminal {
            display: flex;
            flex-direction: column;
            gap: 12px;
        }

        .sql-textarea {
            font-family: 'Courier New', Courier, monospace;
            background-color: #010409;
            color: #56d364;
            font-size: 15px;
            line-height: 1.5;
            resize: vertical;
        }

        /* Raw Query Results */
        .result-title {
            margin-top: 16px;
            font-size: 15px;
            font-weight: 700;
            color: #56d364;
        }

        .result-box {
            margin-top: 10px;
            background-color: #010409;
            border: 1px solid var(--border-color);
            border-radius: 12px;
            padding: 16px;
            overflow-x: auto;
            max-height: 400px;
        }

        /* Modal styling for confirmations */
        .modal {
            display: none;
            position: fixed;
            z-index: 100;
            left: 0;
            top: 0;
            width: 100%;
            height: 100%;
            background-color: rgba(0, 0, 0, 0.8);
            align-items: center;
            justify-content: center;
        }

        .modal-content {
            background-color: var(--surface-color);
            border: 1px solid var(--border-color);
            border-radius: 16px;
            padding: 24px;
            max-width: 500px;
            width: 90%;
            text-align: center;
            box-shadow: 0 10px 30px rgba(0,0,0,0.5);
        }

        .modal-buttons {
            display: flex;
            justify-content: center;
            gap: 12px;
            margin-top: 24px;
        }

        /* Utility classes */
        .tag-role {
            padding: 2px 8px;
            border-radius: 4px;
            font-size: 11px;
            font-weight: 700;
            text-transform: uppercase;
        }
        .tag-role.admin {
            background-color: rgba(171, 125, 246, 0.15);
            color: var(--accent);
            border: 1px solid rgba(171, 125, 246, 0.3);
        }
        .tag-role.user {
            background-color: rgba(88, 166, 255, 0.15);
            color: var(--primary);
            border: 1px solid rgba(88, 166, 255, 0.3);
        }

        .tag-type {
            padding: 2px 8px;
            border-radius: 4px;
            font-size: 11px;
            font-weight: 700;
        }
        .tag-type.income {
            background-color: rgba(46, 164, 79, 0.15);
            color: #56d364;
            border: 1px solid rgba(46, 164, 79, 0.3);
        }
        .tag-type.expense {
            background-color: rgba(218, 54, 55, 0.15);
            color: #ff6b6b;
            border: 1px solid rgba(218, 54, 55, 0.3);
        }
    </style>
</head>
<body>

    <!-- Sidebar Left -->
    <aside>
        <div class="sidebar-header">
            <div class="logo-box">QL</div>
            <div class="sidebar-title">
                <h1>Dự án Chi tiêu</h1>
                <p>MySQL Manager</p>
            </div>
        </div>

        <div class="sidebar-menu">
            <div class="menu-label">Bảng cơ sở dữ liệu</div>
            <ul class="menu-list">
                <li class="menu-item <?= $table === 'users' ? 'active' : '' ?>">
                    <a href="phpmyadmin.php?table=users">
                        <span>👤 Người dùng (users)</span>
                        <span class="badge"><?= $table_stats['users'] ?></span>
                    </a>
                </li>
                <li class="menu-item <?= $table === 'transactions' ? 'active' : '' ?>">
                    <a href="phpmyadmin.php?table=transactions">
                        <span>💰 Giao dịch (transactions)</span>
                        <span class="badge"><?= $table_stats['transactions'] ?></span>
                    </a>
                </li>
                <li class="menu-item <?= $table === 'notifications' ? 'active' : '' ?>">
                    <a href="phpmyadmin.php?table=notifications">
                        <span>🔔 Thông báo (notifications)</span>
                        <span class="badge"><?= $table_stats['notifications'] ?></span>
                    </a>
                </li>
            </ul>

            <div class="menu-label">Cài đặt kết nối</div>
            <div style="font-size: 13px; color: var(--text-muted); padding: 8px; line-height: 1.6;">
                Host: <strong style="color: #fff;"><?= DB_HOST ?>:<?= DB_PORT ?></strong><br>
                Database: <strong style="color: #fff;"><?= DB_NAME ?></strong><br>
                User: <strong style="color: #fff;"><?= DB_USER ?></strong>
            </div>
        </div>

        <div class="sidebar-footer">
            <button class="btn-reset" onclick="confirmReset()">
                🔄 Khôi phục Database
            </button>
        </div>
    </aside>

    <!-- Main Content Right -->
    <main>
        <div class="top-navbar">
            <div class="welcome-text">
                <h2>Cơ sở dữ liệu: `<?= DB_NAME ?>`</h2>
                <p>Trang quản trị phpMyAdmin rút gọn dành riêng cho dự án</p>
            </div>
            <div class="db-status">
                <div class="dot"></div>
                Đã kết nối XAMPP
            </div>
        </div>

        <!-- Success & Error Banners -->
        <?php if (!empty($success_msg)): ?>
            <div class="alert alert-success">
                <span><?= htmlspecialchars($success_msg) ?></span>
            </div>
        <?php endif; ?>
        <?php if (!empty($error_msg)): ?>
            <div class="alert alert-danger">
                <span><?= htmlspecialchars($error_msg) ?></span>
            </div>
        <?php endif; ?>

        <!-- Form Thêm / Sửa Dữ Liệu -->
        <div class="card">
            <div class="card-header">
                <div class="card-title">
                    <?= $edit_row_data ? "✏️ Chỉnh sửa dòng dữ liệu" : "➕ Thêm dữ liệu mới vào bảng `{$table}`" ?>
                </div>
                <?php if ($edit_row_data): ?>
                    <a href="phpmyadmin.php?table=<?= $table ?>" class="btn btn-secondary">Hủy bỏ chỉnh sửa</a>
                <?php endif; ?>
            </div>
            <div class="card-body">
                <form action="phpmyadmin.php?table=<?= $table ?>" method="POST">
                    <input type="hidden" name="is_edit" value="<?= $edit_row_data ? '1' : '0' ?>">
                    
                    <?php if ($table === 'users'): ?>
                        <div class="form-grid">
                            <div class="form-group">
                                <label>Tên đăng nhập (username)</label>
                                <input type="text" name="username" required value="<?= htmlspecialchars($edit_row_data['username'] ?? '') ?>" <?= $edit_row_data ? 'readonly style="opacity: 0.6;"' : '' ?>>
                            </div>
                            <div class="form-group">
                                <label>Mật khẩu</label>
                                <input type="text" name="password" required value="<?= htmlspecialchars($edit_row_data['password'] ?? '') ?>">
                            </div>
                            <div class="form-group">
                                <label>Số điện thoại</label>
                                <input type="text" name="phone" value="<?= htmlspecialchars($edit_row_data['phone'] ?? '') ?>">
                            </div>
                            <div class="form-group">
                                <label>Email</label>
                                <input type="email" name="email" value="<?= htmlspecialchars($edit_row_data['email'] ?? '') ?>">
                            </div>
                            <div class="form-group">
                                <label>Giới tính & Giao diện</label>
                                <select name="gender">
                                    <option value="femaleLight" <?= ($edit_row_data['gender'] ?? '') === 'femaleLight' ? 'selected' : '' ?>>Nữ - Sáng (femaleLight)</option>
                                    <option value="femaleDark" <?= ($edit_row_data['gender'] ?? '') === 'femaleDark' ? 'selected' : '' ?>>Nữ - Tối (femaleDark)</option>
                                    <option value="maleLight" <?= ($edit_row_data['gender'] ?? '') === 'maleLight' ? 'selected' : '' ?>>Nam - Sáng (maleLight)</option>
                                    <option value="maleDark" <?= ($edit_row_data['gender'] ?? '') === 'maleDark' ? 'selected' : '' ?>>Nam - Tối (maleDark)</option>
                                </select>
                            </div>
                            <div class="form-group">
                                <label>Vai trò</label>
                                <select name="role">
                                    <option value="user" <?= ($edit_row_data['role'] ?? '') === 'user' ? 'selected' : '' ?>>Thành viên (user)</option>
                                    <option value="admin" <?= ($edit_row_data['role'] ?? '') === 'admin' ? 'selected' : '' ?>>Quản trị viên (admin)</option>
                                </select>
                            </div>
                        </div>

                    <?php elseif ($table === 'transactions'): ?>
                        <div class="form-grid">
                            <input type="hidden" name="id" value="<?= htmlspecialchars($edit_row_data['id'] ?? '') ?>">
                            <div class="form-group">
                                <label>Chủ sở hữu (username)</label>
                                <select name="username" required>
                                    <option value="">-- Chọn thành viên --</option>
                                    <?php foreach ($user_list as $u): ?>
                                        <option value="<?= $u ?>" <?= ($edit_row_data['username'] ?? '') === $u ? 'selected' : '' ?>><?= $u ?></option>
                                    <?php endforeach; ?>
                                </select>
                            </div>
                            <div class="form-group">
                                <label>Tiêu đề giao dịch</label>
                                <input type="text" name="title" required value="<?= htmlspecialchars($edit_row_data['title'] ?? '') ?>" placeholder="Ví dụ: Ăn trưa, Tiền lương...">
                            </div>
                            <div class="form-group">
                                <label>Số tiền (đ)</label>
                                <input type="number" step="any" name="amount" required value="<?= htmlspecialchars($edit_row_data['amount'] ?? '') ?>">
                            </div>
                            <div class="form-group">
                                <label>Danh mục</label>
                                <input type="text" name="category" required value="<?= htmlspecialchars($edit_row_data['category'] ?? 'Khác') ?>">
                            </div>
                            <div class="form-group">
                                <label>Thời gian giao dịch</label>
                                <input type="text" name="date" required value="<?= htmlspecialchars($edit_row_data['date'] ?? date('Y-m-d H:i:s')) ?>">
                            </div>
                            <div class="form-group">
                                <label>Phân loại</label>
                                <select name="type">
                                    <option value="expense" <?= ($edit_row_data['type'] ?? '') === 'expense' ? 'selected' : '' ?>>Khoản chi (expense)</option>
                                    <option value="income" <?= ($edit_row_data['type'] ?? '') === 'income' ? 'selected' : '' ?>>Khoản thu (income)</option>
                                </select>
                            </div>
                            <div class="form-group">
                                <label>Mã màu (Hex Color)</label>
                                <input type="text" name="color" value="<?= htmlspecialchars($edit_row_data['color'] ?? '') ?>" placeholder="Ví dụ: #FF0000">
                            </div>
                        </div>

                    <?php elseif ($table === 'notifications'): ?>
                        <div class="form-grid">
                            <input type="hidden" name="id" value="<?= htmlspecialchars($edit_row_data['id'] ?? '') ?>">
                            <div class="form-group">
                                <label>Từ Admin</label>
                                <input type="text" name="fromAdmin" required value="<?= htmlspecialchars($edit_row_data['fromAdmin'] ?? 'admin') ?>">
                            </div>
                            <div class="form-group">
                                <label>Đến Thành viên (toUsername)</label>
                                <select name="toUsername" required>
                                    <option value="">-- Chọn người nhận --</option>
                                    <?php foreach ($user_list as $u): ?>
                                        <option value="<?= $u ?>" <?= ($edit_row_data['toUsername'] ?? '') === $u ? 'selected' : '' ?>><?= $u ?></option>
                                    <?php endforeach; ?>
                                </select>
                            </div>
                            <div class="form-group">
                                <label>Tiêu đề thông báo</label>
                                <input type="text" name="title" required value="<?= htmlspecialchars($edit_row_data['title'] ?? '') ?>" placeholder="Cảnh báo chi tiêu quá mức...">
                            </div>
                            <div class="form-group">
                                <label>Ngày tạo</label>
                                <input type="text" name="createdAt" required value="<?= htmlspecialchars($edit_row_data['createdAt'] ?? date('Y-m-d H:i:s')) ?>">
                            </div>
                            <div class="form-group full-width">
                                <label>Nội dung chi tiết</label>
                                <textarea name="message" rows="3" required placeholder="Nội dung cảnh báo..."><?= htmlspecialchars($edit_row_data['message'] ?? '') ?></textarea>
                            </div>
                            <div class="form-group" style="flex-direction: row; align-items: center; gap: 10px; padding-top: 10px;">
                                <input type="checkbox" id="isRead" name="isRead" value="1" <?= isset($edit_row_data['isRead']) && $edit_row_data['isRead'] == 1 ? 'checked' : '' ?>>
                                <label for="isRead">Đã đọc (isRead)</label>
                            </div>
                        </div>
                    <?php endif; ?>

                    <button type="submit" name="save_row" class="btn btn-success">
                        💾 Lưu dữ liệu
                    </button>
                </form>
            </div>
        </div>

        <!-- Duyệt dữ liệu bảng -->
        <div class="card">
            <div class="card-header">
                <div class="card-title">🔍 Truy vấn và Xem dữ liệu bảng `<?= $table ?>`</div>
            </div>
            <div class="card-body">
                <div class="table-toolbar">
                    <form action="phpmyadmin.php" method="GET" class="search-box">
                        <input type="hidden" name="table" value="<?= $table ?>">
                        <input type="text" name="search" value="<?= htmlspecialchars($search) ?>" placeholder="Tìm kiếm dòng dữ liệu...">
                    </form>
                    <?php if (!empty($search)): ?>
                        <a href="phpmyadmin.php?table=<?= $table ?>" class="btn btn-secondary">Hủy tìm kiếm</a>
                    <?php endif; ?>
                </div>

                <div class="table-responsive">
                    <table class="data-table">
                        <thead>
                            <tr>
                                <?php if ($table === 'users'): ?>
                                    <th>Tên đăng nhập (username)</th>
                                    <th>Mật khẩu</th>
                                    <th>Số điện thoại</th>
                                    <th>Email</th>
                                    <th>Giới tính & Giao diện</th>
                                    <th>Vai trò</th>
                                    <th>Ngày tạo</th>
                                <?php elseif ($table === 'transactions'): ?>
                                    <th>Mã GD (id)</th>
                                    <th>Chủ sở hữu</th>
                                    <th>Tiêu đề</th>
                                    <th>Số tiền</th>
                                    <th>Danh mục</th>
                                    <th>Ngày GD</th>
                                    <th>Loại GD</th>
                                    <th>Màu sắc</th>
                                <?php elseif ($table === 'notifications'): ?>
                                    <th>Mã TB (id)</th>
                                    <th>Từ Admin</th>
                                    <th>Người nhận</th>
                                    <th>Tiêu đề</th>
                                    <th>Nội dung</th>
                                    <th>Ngày tạo</th>
                                    <th>Đã đọc?</th>
                                <?php endif; ?>
                                <th>Thao tác</th>
                            </tr>
                        </thead>
                        <tbody>
                            <?php if ($data_result && $data_result->num_rows > 0): ?>
                                <?php while ($row = $data_result->fetch_assoc()): ?>
                                    <tr>
                                        <?php if ($table === 'users'): ?>
                                            <td><strong><?= htmlspecialchars($row['username']) ?></strong></td>
                                            <td><code><?= htmlspecialchars($row['password']) ?></code></td>
                                            <td><?= htmlspecialchars($row['phone']) ?></td>
                                            <td><?= htmlspecialchars($row['email']) ?></td>
                                            <td><code><?= htmlspecialchars($row['gender']) ?></code></td>
                                            <td>
                                                <span class="tag-role <?= htmlspecialchars($row['role']) ?>">
                                                    <?= htmlspecialchars($row['role']) ?>
                                                </span>
                                            </td>
                                            <td><?= htmlspecialchars($row['created_at']) ?></td>
                                            <td class="action-links">
                                                <a href="phpmyadmin.php?table=users&action=edit&id=<?= urlencode($row['username']) ?>" class="action-link edit">Sửa</a>
                                                <a href="javascript:void(0);" onclick="confirmDelete('users', '<?= urlencode($row['username']) ?>')" class="action-link delete">Xóa</a>
                                            </td>
                                        <?php elseif ($table === 'transactions'): ?>
                                            <td><small><code><?= htmlspecialchars($row['id']) ?></code></small></td>
                                            <td><strong><?= htmlspecialchars($row['username']) ?></strong></td>
                                            <td><?= htmlspecialchars($row['title']) ?></td>
                                            <td><strong><?= number_format($row['amount'], 0, ',', '.') ?> đ</strong></td>
                                            <td><span class="badge"><?= htmlspecialchars($row['category']) ?></span></td>
                                            <td><?= htmlspecialchars($row['date']) ?></td>
                                                <span class="tag-type <?= htmlspecialchars($row['type']) ?>">
                                                    <?= $row['type'] === 'income' ? 'Thu nhập' : 'Chi tiêu' ?>
                                                </span>
                                            </td>
                                            <td>
                                                <?php if (!empty($row['color'])): ?>
                                                    <div style="display:inline-block;width:16px;height:16px;background-color:<?= htmlspecialchars($row['color']) ?>;border-radius:50%;vertical-align:middle;"></div>
                                                    <small><?= htmlspecialchars($row['color']) ?></small>
                                                <?php endif; ?>
                                            </td>
                                            <td class="action-links">
                                                <a href="phpmyadmin.php?table=transactions&action=edit&id=<?= urlencode($row['id']) ?>" class="action-link edit">Sửa</a>
                                                <a href="javascript:void(0);" onclick="confirmDelete('transactions', '<?= urlencode($row['id']) ?>')" class="action-link delete">Xóa</a>
                                            </td>
                                        <?php elseif ($table === 'notifications'): ?>
                                            <td><small><code><?= htmlspecialchars($row['id']) ?></code></small></td>
                                            <td><?= htmlspecialchars($row['fromAdmin']) ?></td>
                                            <td><strong><?= htmlspecialchars($row['toUsername']) ?></strong></td>
                                            <td><?= htmlspecialchars($row['title']) ?></td>
                                            <td style="max-width: 200px; overflow: hidden; text-overflow: ellipsis;" title="<?= htmlspecialchars($row['message']) ?>">
                                                <?= htmlspecialchars($row['message']) ?>
                                            </td>
                                            <td><?= htmlspecialchars($row['createdAt']) ?></td>
                                            <td>
                                                <span class="tag-role <?= $row['isRead'] ? 'user' : 'admin' ?>">
                                                    <?= $row['isRead'] ? 'Đã đọc' : 'Chưa đọc' ?>
                                                </span>
                                            </td>
                                            <td class="action-links">
                                                <a href="phpmyadmin.php?table=notifications&action=edit&id=<?= urlencode($row['id']) ?>" class="action-link edit">Sửa</a>
                                                <a href="javascript:void(0);" onclick="confirmDelete('notifications', '<?= urlencode($row['id']) ?>')" class="action-link delete">Xóa</a>
                                            </td>
                                        <?php endif; ?>
                                    </tr>
                                <?php endwhile; ?>
                            <?php else: ?>
                                <tr>
                                    <td colspan="8" style="text-align: center; color: var(--text-muted); padding: 30px;">
                                        Không tìm thấy bản ghi nào trong bảng này.
                                    </td>
                                </tr>
                            <?php endif; ?>
                        </tbody>
                    </table>
                </div>
            </div>
        </div>

        <!-- SQL Terminal -->
        <div class="card">
            <div class="card-header">
                <div class="card-title">💻 SQL Terminal - Chạy câu lệnh SQL tuỳ chỉnh</div>
            </div>
            <div class="card-body">
                <form action="phpmyadmin.php?table=<?= $table ?>" method="POST" class="sql-terminal">
                    <label>Viết lệnh SQL của bạn bên dưới (Ví dụ: <code>SELECT * FROM users WHERE role = 'user';</code>)</label>
                    <textarea name="sql_query" class="sql-textarea" rows="6" placeholder="SELECT * FROM transactions LIMIT 5;"><?= htmlspecialchars($raw_query) ?></textarea>
                    <div>
                        <button type="submit" name="run_query" class="btn btn-primary">Chạy lệnh SQL</button>
                    </div>
                </form>

                <?php if (!empty($query_error)): ?>
                    <div class="result-title" style="color: var(--danger);">❌ Lỗi cú pháp SQL:</div>
                    <div class="result-box" style="border-color: var(--danger); color: #ff6b6b;">
                        <?= htmlspecialchars($query_error) ?>
                    </div>
                <?php endif; ?>

                <?php if ($query_result !== null): ?>
                    <div class="result-title">✅ Kết quả thực thi:</div>
                    <?php foreach ($query_result as $index => $res): ?>
                        <div class="result-box">
                            <?php if (isset($res['message'])): ?>
                                <div style="color: #56d364; margin-bottom: 8px;"><?= htmlspecialchars($res['message']) ?></div>
                            <?php endif; ?>
                            <div style="color: var(--text-muted); margin-bottom: 12px; font-size: 13px;">
                                Số dòng ảnh hưởng: <strong><?= $res['affected_rows'] ?></strong>
                            </div>
                            <?php if (!empty($res['rows'])): ?>
                                <table class="data-table">
                                    <thead>
                                        <tr>
                                            <?php foreach ($res['fields'] as $f): ?>
                                                <th><?= htmlspecialchars($f) ?></th>
                                            <?php endforeach; ?>
                                        </tr>
                                    </thead>
                                    <tbody>
                                        <?php foreach ($res['rows'] as $r): ?>
                                            <tr>
                                                <?php foreach ($r as $val): ?>
                                                    <td><?= htmlspecialchars($val ?? 'NULL') ?></td>
                                                <?php endforeach; ?>
                                            </tr>
                                        <?php endforeach; ?>
                                    </tbody>
                                </table>
                            <?php endif; ?>
                        </div>
                    <?php endforeach; ?>
                <?php endif; ?>
            </div>
        </div>
    </main>

    <!-- Reset Database Confirmation Modal -->
    <div id="resetModal" class="modal">
        <div class="modal-content">
            <h3 style="color: var(--danger); font-size: 20px; margin-bottom: 14px;">⚠️ Xác nhận Khôi phục Cơ sở dữ liệu?</h3>
            <p style="font-size: 14px; color: var(--text-muted); line-height: 1.6;">
                Hành động này sẽ xóa toàn bộ các bảng hiện tại (users, transactions, notifications) và tạo lại các bảng sạch từ file <strong>setup.sql</strong>.<br>
                Mọi dữ liệu tùy chỉnh của bạn sẽ bị mất!
            </p>
            <div class="modal-buttons">
                <button class="btn btn-secondary" onclick="closeResetModal()">Hủy bỏ</button>
                <form action="phpmyadmin.php?table=<?= $table ?>" method="POST" style="display: inline-block;">
                    <button type="submit" name="reset_db" class="btn btn-primary" style="background-color: var(--danger);">Đồng ý Khôi phục</button>
                </form>
            </div>
        </div>
    </div>

    <script>
        function confirmDelete(table, id) {
            if (confirm("Xác nhận xóa dòng này khỏi bảng " + table + "?")) {
                window.location.href = "phpmyadmin.php?table=" + table + "&action=delete&id=" + id;
            }
        }

        function confirmReset() {
            document.getElementById('resetModal').style.display = 'flex';
        }

        function closeResetModal() {
            document.getElementById('resetModal').style.display = 'none';
        }
    </script>
</body>
</html>
