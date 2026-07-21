<?php
/**
 * Web Admin Dashboard - Quản lý Chi tiêu
 * Đặt file này vào: C:\xampp\htdocs\expense_api\admin.php
 * Truy cập: http://localhost/expense_api/admin.php
 */

session_start();
require_once 'db_config.php';

$conn = getConnection();
$error_message = '';
$success_message = '';

// ==========================================
// ĐĂNG NHẬP / ĐĂNG XUẤT
// ==========================================
if (isset($_GET['action']) && $_GET['action'] === 'logout') {
    unset($_SESSION['admin_logged_in']);
    session_destroy();
    header('Location: admin.php');
    exit();
}

if ($_SERVER['REQUEST_METHOD'] === 'POST' && isset($_POST['login'])) {
    $username = trim($_POST['username'] ?? '');
    $password = trim($_POST['password'] ?? '');

    // Kiểm tra thông tin đăng nhập trong DB hoặc mặc định admin/admin123
    $stmt = $conn->prepare("SELECT * FROM users WHERE username = ? AND role = 'admin'");
    $stmt->bind_param('s', $username);
    $stmt->execute();
    $user = $stmt->get_result()->fetch_assoc();

    if ($user && $user['password'] === $password) {
        $_SESSION['admin_logged_in'] = true;
        $_SESSION['admin_username'] = $username;
        header('Location: admin.php');
        exit();
    } else if ($username === 'admin' && $password === 'admin123') {
        // Fallback tài khoản admin mặc định
        $_SESSION['admin_logged_in'] = true;
        $_SESSION['admin_username'] = 'admin';
        header('Location: admin.php');
        exit();
    } else {
        $error_message = 'Tên đăng nhập hoặc mật khẩu không chính xác!';
    }
}

// ==========================================
// XỬ LÝ ACTIONS (Khi đã đăng nhập)
// ==========================================
if (isset($_SESSION['admin_logged_in']) && $_SESSION['admin_logged_in'] === true) {

    // 1. Xóa người dùng
    if (isset($_POST['delete_user'])) {
        $user_to_delete = trim($_POST['username_to_delete'] ?? '');
        if ($user_to_delete && $user_to_delete !== 'admin') {
            $stmt = $conn->prepare("DELETE FROM users WHERE username = ?");
            $stmt->bind_param('s', $user_to_delete);
            if ($stmt->execute()) {
                $success_message = "Đã xóa người dùng '$user_to_delete' và toàn bộ dữ liệu liên quan thành công!";
            } else {
                $error_message = "Không thể xóa người dùng: " . $conn->error;
            }
        }
    }

    // 2. Gửi thông báo/cảnh báo
    if (isset($_POST['send_alert'])) {
        $to_user = trim($_POST['to_username'] ?? '');
        $title = trim($_POST['title'] ?? '');
        $message = trim($_POST['message'] ?? '');

        if ($to_user && $title && $message) {
            $id = uniqid('notif_', true);
            $from_admin = $_SESSION['admin_username'];
            $created_at = date('Y-m-d H:i:s');

            if ($to_user === '__all__') {
                // Gửi cho tất cả người dùng (trừ admin)
                $res = $conn->query("SELECT username FROM users WHERE role != 'admin'");
                $count = 0;
                while ($row = $res->fetch_assoc()) {
                    $stmt = $conn->prepare("INSERT INTO notifications (id, fromAdmin, toUsername, title, message, createdAt, isRead) VALUES (?, ?, ?, ?, ?, ?, 0)");
                    $notif_id = uniqid('notif_', true);
                    $stmt->bind_param('ssssss', $notif_id, $from_admin, $row['username'], $title, $message, $created_at);
                    if ($stmt->execute()) $count++;
                }
                $success_message = "Đã gửi cảnh báo thành công tới $count người dùng!";
            } else {
                // Gửi cá nhân
                $stmt = $conn->prepare("INSERT INTO notifications (id, fromAdmin, toUsername, title, message, createdAt, isRead) VALUES (?, ?, ?, ?, ?, ?, 0)");
                $stmt->bind_param('ssssss', $id, $from_admin, $to_user, $title, $message, $created_at);
                if ($stmt->execute()) {
                    $success_message = "Đã gửi cảnh báo thành công tới người dùng '$to_user'!";
                } else {
                    $error_message = "Không thể gửi cảnh báo: " . $conn->error;
                }
            }
        } else {
            $error_message = "Vui lòng nhập đầy đủ thông tin để gửi cảnh báo!";
        }
    }

    // ==========================================
    // LẤY DỮ LIỆU HIỂN THỊ
    // ==========================================
    // Thống kê
    $stat_users = $conn->query("SELECT COUNT(*) as c FROM users WHERE role != 'admin'")->fetch_assoc()['c'] ?? 0;
    $stat_income = $conn->query("SELECT SUM(amount) as s FROM transactions WHERE type = 'income'")->fetch_assoc()['s'] ?? 0;
    $stat_expense = $conn->query("SELECT SUM(amount) as s FROM transactions WHERE type = 'expense'")->fetch_assoc()['s'] ?? 0;
    $stat_txs = $conn->query("SELECT COUNT(*) as c FROM transactions")->fetch_assoc()['c'] ?? 0;
    $balance = $stat_income - $stat_expense;

    // Danh sách người dùng
    $users_result = $conn->query("SELECT username, phone, email, gender, role, created_at FROM users ORDER BY created_at DESC");
    $users_list = [];
    while ($row = $users_result->fetch_assoc()) {
        $users_list[] = $row;
    }

    // Danh sách giao dịch (có lọc/tìm kiếm)
    $search = trim($_GET['search'] ?? '');
    $filter_type = trim($_GET['type'] ?? '');
    
    $query = "SELECT t.*, u.email FROM transactions t JOIN users u ON t.username = u.username";
    $conditions = [];
    $params = [];
    $types = "";

    if ($search !== '') {
        $conditions[] = "(t.username LIKE ? OR t.title LIKE ? OR t.category LIKE ?)";
        $search_param = "%$search%";
        $params[] = $search_param;
        $params[] = $search_param;
        $params[] = $search_param;
        $types .= "sss";
    }

    if ($filter_type === 'income' || $filter_type === 'expense') {
        $conditions[] = "t.type = ?";
        $params[] = $filter_type;
        $types .= "s";
    }

    if (count($conditions) > 0) {
        $query .= " WHERE " . implode(" AND ", $conditions);
    }
    
    $query .= " ORDER BY t.date DESC LIMIT 500";
    
    $stmt = $conn->prepare($query);
    if (count($params) > 0) {
        $stmt->bind_param($types, ...$params);
    }
    $stmt->execute();
    $txs_result = $stmt->get_result();
    $txs_list = [];
    while ($row = $txs_result->fetch_assoc()) {
        $txs_list[] = $row;
    }
}
?>
<!DOCTYPE html>
<html lang="vi">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Hệ thống Quản trị Chi tiêu - Expense Admin</title>
    <link href="https://fonts.googleapis.com/css2?family=Outfit:wght@300;400;500;600;700&display=swap" rel="stylesheet">
    <style>
        :root {
            --bg-primary: #0f172a;
            --bg-secondary: #1e293b;
            --accent: #6366f1;
            --accent-hover: #4f46e5;
            --text-main: #f8fafc;
            --text-muted: #94a3b8;
            --card-bg: rgba(30, 41, 59, 0.7);
            --border-color: rgba(255, 255, 255, 0.08);
            --success: #10b981;
            --danger: #ef4444;
            --warning: #f59e0b;
        }

        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
            font-family: 'Outfit', sans-serif;
        }

        body {
            background-color: var(--bg-primary);
            color: var(--text-main);
            min-height: 100vh;
            display: flex;
            overflow-x: hidden;
        }

        /* LOGIN STYLE */
        .login-container {
            display: flex;
            justify-content: center;
            align-items: center;
            width: 100%;
            min-height: 100vh;
            background: radial-gradient(circle at top right, rgba(99, 102, 241, 0.15), transparent),
                        radial-gradient(circle at bottom left, rgba(239, 68, 68, 0.05), transparent);
        }

        .login-card {
            background: var(--card-bg);
            backdrop-filter: blur(16px);
            border: 1px solid var(--border-color);
            padding: 2.5rem;
            border-radius: 24px;
            width: 100%;
            max-width: 440px;
            box-shadow: 0 20px 40px rgba(0, 0, 0, 0.3);
            animation: fadeIn 0.6s ease-out;
        }

        @keyframes fadeIn {
            from { opacity: 0; transform: translateY(20px); }
            to { opacity: 1; transform: translateY(0); }
        }

        .login-card h2 {
            font-size: 2rem;
            font-weight: 700;
            margin-bottom: 0.5rem;
            background: linear-gradient(135deg, #fff 0%, var(--text-muted) 100%);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
            text-align: center;
        }

        .login-card p {
            color: var(--text-muted);
            text-align: center;
            margin-bottom: 2rem;
            font-size: 0.95rem;
        }

        .form-group {
            margin-bottom: 1.25rem;
        }

        .form-group label {
            display: block;
            margin-bottom: 0.5rem;
            font-size: 0.9rem;
            font-weight: 500;
            color: var(--text-muted);
        }

        .form-control {
            width: 100%;
            background: rgba(15, 23, 42, 0.6);
            border: 1px solid var(--border-color);
            padding: 0.8rem 1rem;
            border-radius: 12px;
            color: #fff;
            font-size: 1rem;
            transition: all 0.3s;
        }

        .form-control:focus {
            outline: none;
            border-color: var(--accent);
            box-shadow: 0 0 0 2px rgba(99, 102, 241, 0.2);
        }

        .btn {
            display: inline-flex;
            align-items: center;
            justify-content: center;
            width: 100%;
            padding: 0.8rem 1.5rem;
            background: var(--accent);
            color: #fff;
            border: none;
            border-radius: 12px;
            font-size: 1rem;
            font-weight: 600;
            cursor: pointer;
            transition: all 0.3s;
        }

        .btn:hover {
            background: var(--accent-hover);
            transform: translateY(-1px);
        }

        .btn-danger {
            background: var(--danger);
        }
        .btn-danger:hover {
            background: #dc2626;
        }

        .alert {
            padding: 1rem;
            border-radius: 12px;
            margin-bottom: 1.5rem;
            font-size: 0.9rem;
            font-weight: 500;
        }

        .alert-danger {
            background: rgba(239, 68, 68, 0.15);
            border: 1px solid rgba(239, 68, 68, 0.3);
            color: #fca5a5;
        }

        .alert-success {
            background: rgba(16, 185, 129, 0.15);
            border: 1px solid rgba(16, 185, 129, 0.3);
            color: #a7f3d0;
        }

        /* MAIN LAYOUT */
        .sidebar {
            width: 260px;
            background: var(--bg-secondary);
            border-right: 1px solid var(--border-color);
            display: flex;
            flex-direction: column;
            padding: 2rem 1.5rem;
            position: fixed;
            height: 100vh;
        }

        .logo-area {
            display: flex;
            align-items: center;
            gap: 0.75rem;
            font-weight: 700;
            font-size: 1.3rem;
            margin-bottom: 2.5rem;
        }

        .logo-icon {
            background: linear-gradient(135deg, var(--accent) 0%, #a5b4fc 100%);
            width: 36px;
            height: 36px;
            border-radius: 10px;
            display: flex;
            align-items: center;
            justify-content: center;
            font-weight: bold;
            color: #fff;
        }

        .nav-menu {
            list-style: none;
            display: flex;
            flex-direction: column;
            gap: 0.5rem;
        }

        .nav-item a {
            display: flex;
            align-items: center;
            gap: 1rem;
            padding: 0.8rem 1rem;
            color: var(--text-muted);
            text-decoration: none;
            border-radius: 12px;
            font-weight: 500;
            transition: all 0.3s;
            cursor: pointer;
        }

        .nav-item.active a, .nav-item a:hover {
            color: #fff;
            background: rgba(99, 102, 241, 0.15);
        }

        .nav-item.active a {
            border-left: 3px solid var(--accent);
            border-top-left-radius: 0;
            border-bottom-left-radius: 0;
        }

        .main-content {
            margin-left: 260px;
            width: calc(100% - 260px);
            padding: 2.5rem;
        }

        .header-bar {
            display: flex;
            justify-content: space-between;
            align-items: center;
            margin-bottom: 2.5rem;
        }

        .header-bar h1 {
            font-size: 2rem;
            font-weight: 700;
        }

        .user-profile {
            display: flex;
            align-items: center;
            gap: 1rem;
            background: var(--bg-secondary);
            padding: 0.5rem 1rem 0.5rem 0.5rem;
            border-radius: 50px;
            border: 1px solid var(--border-color);
        }

        .avatar {
            width: 32px;
            height: 32px;
            border-radius: 50%;
            background: var(--accent);
            display: flex;
            align-items: center;
            justify-content: center;
            font-weight: bold;
        }

        /* STATS CARDS */
        .stats-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
            gap: 1.5rem;
            margin-bottom: 2.5rem;
        }

        .stat-card {
            background: var(--card-bg);
            border: 1px solid var(--border-color);
            border-radius: 20px;
            padding: 1.5rem;
            box-shadow: 0 4px 20px rgba(0, 0, 0, 0.15);
            transition: transform 0.3s;
        }

        .stat-card:hover {
            transform: translateY(-4px);
        }

        .stat-header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            margin-bottom: 1rem;
            color: var(--text-muted);
            font-size: 0.9rem;
            font-weight: 500;
        }

        .stat-icon {
            width: 40px;
            height: 40px;
            border-radius: 12px;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 1.25rem;
        }

        .icon-blue { background: rgba(59, 130, 246, 0.15); color: #3b82f6; }
        .icon-green { background: rgba(16, 185, 129, 0.15); color: #10b981; }
        .icon-red { background: rgba(239, 68, 68, 0.15); color: #ef4444; }
        .icon-purple { background: rgba(139, 92, 246, 0.15); color: #8b5cf6; }

        .stat-value {
            font-size: 1.75rem;
            font-weight: 700;
            letter-spacing: -0.5px;
        }

        /* TABLES & CARDS */
        .content-card {
            background: var(--card-bg);
            border: 1px solid var(--border-color);
            border-radius: 20px;
            padding: 2rem;
            box-shadow: 0 4px 20px rgba(0, 0, 0, 0.15);
            margin-bottom: 2rem;
        }

        .content-header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            margin-bottom: 1.5rem;
        }

        .content-header h3 {
            font-size: 1.25rem;
            font-weight: 600;
        }

        .table-responsive {
            width: 100%;
            overflow-x: auto;
        }

        table {
            width: 100%;
            border-collapse: collapse;
            text-align: left;
        }

        th {
            padding: 1rem;
            color: var(--text-muted);
            font-weight: 600;
            border-bottom: 1px solid var(--border-color);
            font-size: 0.9rem;
        }

        td {
            padding: 1rem;
            border-bottom: 1px solid rgba(255, 255, 255, 0.04);
            font-size: 0.95rem;
        }

        tr:last-child td {
            border-bottom: none;
        }

        .badge {
            display: inline-flex;
            padding: 0.25rem 0.6rem;
            border-radius: 50px;
            font-size: 0.8rem;
            font-weight: 600;
        }

        .badge-income { background: rgba(16, 185, 129, 0.15); color: #10b981; }
        .badge-expense { background: rgba(239, 68, 68, 0.15); color: #ef4444; }
        .badge-admin { background: rgba(99, 102, 241, 0.15); color: #8b5cf6; }
        .badge-user { background: rgba(245, 158, 11, 0.15); color: #f59e0b; }

        /* FILTER FORM */
        .filter-form {
            display: flex;
            gap: 1rem;
            margin-bottom: 1.5rem;
            flex-wrap: wrap;
        }

        .filter-form .form-control {
            width: auto;
            min-width: 200px;
        }

        .tab-section {
            display: none;
        }

        .tab-section.active {
            display: block;
            animation: fadeIn 0.4s ease-out;
        }
    </style>
</head>
<body>

<?php if (!isset($_SESSION['admin_logged_in']) || $_SESSION['admin_logged_in'] !== true): ?>
    <!-- LOGIN PAGE -->
    <div class="login-container">
        <div class="login-card">
            <h2>Đăng nhập Admin</h2>
            <p>Nhập thông tin quản trị viên hệ thống</p>

            <?php if ($error_message !== ''): ?>
                <div class="alert alert-danger"><?php echo $error_message; ?></div>
            <?php endif; ?>

            <form method="POST" action="admin.php">
                <div class="form-group">
                    <label for="username">Tên tài khoản</label>
                    <input type="text" id="username" name="username" class="form-control" placeholder="admin" required>
                </div>
                <div class="form-group">
                    <label for="password">Mật khẩu</label>
                    <input type="password" id="password" name="password" class="form-control" placeholder="••••••••" required>
                </div>
                <button type="submit" name="login" class="btn">Đăng Nhập</button>
            </form>
        </div>
    </div>

<?php else: ?>
    <!-- MAIN ADMIN PANEL -->
    
    <!-- Sidebar -->
    <div class="sidebar">
        <div class="logo-area">
            <div class="logo-icon">$</div>
            <span>Expense Admin</span>
        </div>
        
        <ul class="nav-menu">
            <li class="nav-item active" data-tab="dashboard">
                <a onclick="switchTab('dashboard')">
                    <svg width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" viewBox="0 0 24 24"><path d="M4 6a2 2 0 012-2h2a2 2 0 012 2v4a2 2 0 01-2 2H6a2 2 0 01-2-2V6zM14 6a2 2 0 012-2h2a2 2 0 012 2v4a2 2 0 01-2 2h-2a2 2 0 01-2-2V6zM4 16a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2H6a2 2 0 01-2-2v-2zM14 16a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2h-2a2 2 0 01-2-2v-2z"/></svg>
                    <span>Thống kê</span>
                </a>
            </li>
            <li class="nav-item" data-tab="users">
                <a onclick="switchTab('users')">
                    <svg width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" viewBox="0 0 24 24"><path d="M12 4.354a4 4 0 110 5.292M15 21H3v-1a6 6 0 0112 0v1zm0 0h6v-1a6 6 0 00-9-5.197M13 7a3 3 0 11-6 0 3 3 0 016 0z"/></svg>
                    <span>Người dùng</span>
                </a>
            </li>
            <li class="nav-item" data-tab="transactions">
                <a onclick="switchTab('transactions')">
                    <svg width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" viewBox="0 0 24 24"><path d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-6 9l2 2 4-4"/></svg>
                    <span>Lịch sử chi tiêu</span>
                </a>
            </li>
            <li class="nav-item" data-tab="alerts">
                <a onclick="switchTab('alerts')">
                    <svg width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" viewBox="0 0 24 24"><path d="M15 17h5l-1.405-1.405A2.032 2.032 0 0118 14.158V11a6.002 6.002 0 00-4-5.659V5a2 2 0 10-4 0v.341C7.67 6.165 6 8.388 6 11v3.159c0 .538-.214 1.055-.595 1.436L4 17h5m6 0v1a3 3 0 11-6 0v-1m6 0H9"/></svg>
                    <span>Gửi cảnh báo</span>
                </a>
            </li>
            <li class="nav-item" style="margin-top: auto;">
                <a href="admin.php?action=logout">
                    <svg width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" viewBox="0 0 24 24"><path d="M17 16l4-4m0 0l-4-4m4 4H7m6 4v1a3 3 0 01-3 3H6a3 3 0 01-3-3V7a3 3 0 013-3h4a3 3 0 013 3v1"/></svg>
                    <span>Đăng xuất</span>
                </a>
            </li>
        </ul>
    </div>

    <!-- Main Content Area -->
    <div class="main-content">
        <!-- Header -->
        <div class="header-bar">
            <h1>Hệ thống Quản trị</h1>
            
            <div class="user-profile">
                <div class="avatar">A</div>
                <span>Chào, Admin!</span>
            </div>
        </div>

        <!-- Alerts -->
        <?php if ($success_message !== ''): ?>
            <div class="alert alert-success"><?php echo $success_message; ?></div>
        <?php endif; ?>
        <?php if ($error_message !== ''): ?>
            <div class="alert alert-danger"><?php echo $error_message; ?></div>
        <?php endif; ?>

        <!-- ==========================================
             TAB: DASHBOARD
             ========================================== -->
        <div id="tab-dashboard" class="tab-section active">
            <div class="stats-grid">
                <div class="stat-card">
                    <div class="stat-header">
                        <span>Tổng Người Dùng</span>
                        <div class="stat-icon icon-blue">👤</div>
                    </div>
                    <div class="stat-value"><?php echo number_format($stat_users); ?></div>
                </div>
                <div class="stat-card">
                    <div class="stat-header">
                        <span>Tổng Khoản Thu</span>
                        <div class="stat-icon icon-green">📈</div>
                    </div>
                    <div class="stat-value" style="color: var(--success);"><?php echo number_format($stat_income); ?>đ</div>
                </div>
                <div class="stat-card">
                    <div class="stat-header">
                        <span>Tổng Khoản Chi</span>
                        <div class="stat-icon icon-red">📉</div>
                    </div>
                    <div class="stat-value" style="color: var(--danger);"><?php echo number_format($stat_expense); ?>đ</div>
                </div>
                <div class="stat-card">
                    <div class="stat-header">
                        <span>Số Dư Hệ Thống</span>
                        <div class="stat-icon icon-purple">💰</div>
                    </div>
                    <div class="stat-value"><?php echo number_format($balance); ?>đ</div>
                </div>
            </div>

            <div class="content-card">
                <div class="content-header">
                    <h3>Giao dịch gần đây</h3>
                </div>
                <div class="table-responsive">
                    <table>
                        <thead>
                            <tr>
                                <th>Người dùng</th>
                                <th>Tên giao dịch</th>
                                <th>Số tiền</th>
                                <th>Danh mục</th>
                                <th>Thời gian</th>
                                <th>Loại</th>
                            </tr>
                        </thead>
                        <tbody>
                            <?php 
                            $recent_txs = array_slice($txs_list, 0, 8);
                            if (count($recent_txs) === 0): 
                            ?>
                                <tr>
                                    <td colspan="6" style="text-align: center; color: var(--text-muted);">Chưa có giao dịch nào</td>
                                </tr>
                            <?php else: ?>
                                <?php foreach ($recent_txs as $tx): ?>
                                    <tr>
                                        <td><strong><?php echo htmlspecialchars($tx['username']); ?></strong></td>
                                        <td><?php echo htmlspecialchars($tx['title']); ?></td>
                                        <td style="font-weight: bold; color: <?php echo $tx['type'] === 'income' ? 'var(--success)' : 'var(--danger)'; ?>">
                                            <?php echo $tx['type'] === 'income' ? '+' : '-'; ?><?php echo number_format($tx['amount']); ?>đ
                                        </td>
                                        <td><span class="badge" style="background: rgba(255,255,255,0.06);"><?php echo htmlspecialchars($tx['category']); ?></span></td>
                                        <td><?php echo date('d/m/Y H:i', strtotime($tx['date'])); ?></td>
                                        <td>
                                            <span class="badge <?php echo $tx['type'] === 'income' ? 'badge-income' : 'badge-expense'; ?>">
                                                <?php echo $tx['type'] === 'income' ? 'Thu' : 'Chi'; ?>
                                            </span>
                                        </td>
                                    </tr>
                                <?php endforeach; ?>
                            <?php endif; ?>
                        </tbody>
                    </table>
                </div>
            </div>
        </div>

        <!-- ==========================================
             TAB: USERS
             ========================================== -->
        <div id="tab-users" class="tab-section">
            <div class="content-card">
                <div class="content-header">
                    <h3>Danh sách người dùng</h3>
                </div>
                <div class="table-responsive">
                    <table>
                        <thead>
                            <tr>
                                <th>Tên người dùng</th>
                                <th>Vai trò</th>
                                <th>Số điện thoại</th>
                                <th>Email</th>
                                <th>Giới tính</th>
                                <th>Ngày đăng ký</th>
                                <th style="text-align: right;">Hành động</th>
                            </tr>
                        </thead>
                        <tbody>
                            <?php if (count($users_list) === 0): ?>
                                <tr>
                                    <td colspan="7" style="text-align: center; color: var(--text-muted);">Không tìm thấy người dùng nào</td>
                                </tr>
                            <?php else: ?>
                                <?php foreach ($users_list as $u): ?>
                                    <tr>
                                        <td><strong><?php echo htmlspecialchars($u['username']); ?></strong></td>
                                        <td>
                                            <span class="badge <?php echo $u['role'] === 'admin' ? 'badge-admin' : 'badge-user'; ?>">
                                                <?php echo htmlspecialchars($u['role']); ?>
                                            </span>
                                        </td>
                                        <td><?php echo htmlspecialchars($u['phone'] ?: '-'); ?></td>
                                        <td><?php echo htmlspecialchars($u['email'] ?: '-'); ?></td>
                                        <td><?php echo htmlspecialchars($u['gender']); ?></td>
                                        <td><?php echo date('d/m/Y H:i', strtotime($u['created_at'])); ?></td>
                                        <td style="text-align: right;">
                                            <?php if ($u['role'] !== 'admin'): ?>
                                                <form method="POST" action="admin.php" style="display:inline;" onsubmit="return confirm('Bạn có chắc chắn muốn xóa người dùng này cùng tất cả giao dịch của họ?');">
                                                    <input type="hidden" name="username_to_delete" value="<?php echo htmlspecialchars($u['username']); ?>">
                                                    <button type="submit" name="delete_user" class="btn btn-danger" style="padding: 0.4rem 0.8rem; font-size: 0.85rem; width: auto;">Xóa</button>
                                                </form>
                                            <?php else: ?>
                                                <span style="color: var(--text-muted); font-size: 0.85rem;">Không thể xóa</span>
                                            <?php endif; ?>
                                        </td>
                                    </tr>
                                <?php endforeach; ?>
                            <?php endif; ?>
                        </tbody>
                    </table>
                </div>
            </div>
        </div>

        <!-- ==========================================
             TAB: TRANSACTIONS
             ========================================== -->
        <div id="tab-transactions" class="tab-section">
            <div class="content-card">
                <div class="content-header">
                    <h3>Bộ lọc & Lịch sử Giao dịch</h3>
                </div>
                
                <form method="GET" action="admin.php" class="filter-form">
                    <input type="text" name="search" class="form-control" placeholder="Tìm người dùng, tên, danh mục..." value="<?php echo htmlspecialchars($search); ?>">
                    
                    <select name="type" class="form-control" style="background-color: var(--bg-primary);">
                        <option value="">-- Tất cả loại --</option>
                        <option value="income" <?php if ($filter_type === 'income') echo 'selected'; ?>>Khoản thu (Income)</option>
                        <option value="expense" <?php if ($filter_type === 'expense') echo 'selected'; ?>>Khoản chi (Expense)</option>
                    </select>
                    
                    <button type="submit" class="btn" style="width: auto;">Áp dụng</button>
                    <?php if ($search !== '' || $filter_type !== ''): ?>
                        <a href="admin.php" class="btn btn-danger" style="width: auto; text-decoration: none;">Xóa bộ lọc</a>
                    <?php endif; ?>
                </form>

                <div class="table-responsive">
                    <table>
                        <thead>
                            <tr>
                                <th>Người dùng</th>
                                <th>Email</th>
                                <th>Tên giao dịch</th>
                                <th>Số tiền</th>
                                <th>Danh mục</th>
                                <th>Thời gian</th>
                                <th>Loại</th>
                            </tr>
                        </thead>
                        <tbody>
                            <?php if (count($txs_list) === 0): ?>
                                <tr>
                                    <td colspan="7" style="text-align: center; color: var(--text-muted);">Không tìm thấy giao dịch nào</td>
                                </tr>
                            <?php else: ?>
                                <?php foreach ($txs_list as $tx): ?>
                                    <tr>
                                        <td><strong><?php echo htmlspecialchars($tx['username']); ?></strong></td>
                                        <td><span style="color: var(--text-muted); font-size: 0.85rem;"><?php echo htmlspecialchars($tx['email']); ?></span></td>
                                        <td><?php echo htmlspecialchars($tx['title']); ?></td>
                                        <td style="font-weight: bold; color: <?php echo $tx['type'] === 'income' ? 'var(--success)' : 'var(--danger)'; ?>">
                                            <?php echo $tx['type'] === 'income' ? '+' : '-'; ?><?php echo number_format($tx['amount']); ?>đ
                                        </td>
                                        <td><span class="badge" style="background: rgba(255,255,255,0.06);"><?php echo htmlspecialchars($tx['category']); ?></span></td>
                                        <td><?php echo date('d/m/Y H:i', strtotime($tx['date'])); ?></td>
                                        <td>
                                            <span class="badge <?php echo $tx['type'] === 'income' ? 'badge-income' : 'badge-expense'; ?>">
                                                <?php echo $tx['type'] === 'income' ? 'Thu' : 'Chi'; ?>
                                            </span>
                                        </td>
                                    </tr>
                                <?php endforeach; ?>
                            <?php endif; ?>
                        </tbody>
                    </table>
                </div>
            </div>
        </div>

        <!-- ==========================================
             TAB: ALERTS
             ========================================== -->
        <div id="tab-alerts" class="tab-section">
            <div class="content-card" style="max-width: 600px; margin: 0 auto;">
                <div class="content-header">
                    <h3>Gửi cảnh báo / Thông báo</h3>
                </div>
                
                <form method="POST" action="admin.php">
                    <div class="form-group">
                        <label for="to_username">Người nhận</label>
                        <select name="to_username" id="to_username" class="form-control" style="background-color: var(--bg-primary);" required>
                            <option value="">-- Chọn người nhận --</option>
                            <option value="__all__">Tất cả người dùng</option>
                            <?php foreach ($users_list as $u): ?>
                                <?php if ($u['role'] !== 'admin'): ?>
                                    <option value="<?php echo htmlspecialchars($u['username']); ?>"><?php echo htmlspecialchars($u['username']); ?> (<?php echo htmlspecialchars($u['email']); ?>)</option>
                                <?php endif; ?>
                            <?php endforeach; ?>
                        </select>
                    </div>

                    <div class="form-group">
                        <label for="alert_title">Tiêu đề cảnh báo</label>
                        <input type="text" id="alert_title" name="title" class="form-control" placeholder="Ví dụ: Vượt hạn mức chi tiêu" required>
                    </div>

                    <div class="form-group">
                        <label for="alert_message">Nội dung cảnh báo</label>
                        <textarea id="alert_message" name="message" class="form-control" rows="5" placeholder="Nhập tin nhắn gửi tới người dùng..." required></textarea>
                    </div>

                    <button type="submit" name="send_alert" class="btn">Gửi cảnh báo ngay</button>
                </form>
            </div>
        </div>

    </div>

    <script>
        function switchTab(tabId) {
            // Remove active classes
            document.querySelectorAll('.nav-item').forEach(item => {
                item.classList.remove('active');
            });
            document.querySelectorAll('.tab-section').forEach(section => {
                section.classList.remove('active');
            });

            // Set active
            const activeItem = document.querySelector(`.nav-item[data-tab="${tabId}"]`);
            if (activeItem) activeItem.classList.add('active');

            const activeSection = document.getElementById(`tab-${tabId}`);
            if (activeSection) activeSection.classList.add('active');

            // Save active tab to session storage
            sessionStorage.setItem('active_admin_tab', tabId);
        }

        // Restore tab on reload
        document.addEventListener("DOMContentLoaded", function() {
            const savedTab = sessionStorage.getItem('active_admin_tab');
            const urlParams = new URLSearchParams(window.location.search);
            // If we have filters active, switch automatically to transactions tab
            if (urlParams.has('search') || urlParams.has('type')) {
                switchTab('transactions');
            } else if (savedTab) {
                switchTab(savedTab);
            }
        });
    </script>
<?php endif; ?>

</body>
</html>
<?php $conn->close(); ?>
