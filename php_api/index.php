<?php
/**
 * REST API - Quản lý Chi tiêu
 * Đặt file này vào: C:\xampp\htdocs\expense_api\index.php
 * Truy cập: http://localhost/expense_api/
 */

require_once 'db_config.php';

// CORS - cho phép Flutter Web gọi
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization');
header('Content-Type: application/json; charset=utf-8');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit();
}

$method = $_SERVER['REQUEST_METHOD'];
$uri = trim(parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH), '/');
$parts = explode('/', $uri);

// Loại bỏ prefix nếu chạy trong subdirectory
$apiIndex = array_search('app_qlct', $parts);
if ($apiIndex !== false) {
    $parts = array_slice($parts, $apiIndex + 1);
}

$resource = $parts[0] ?? '';
$param = $parts[1] ?? null;

$body = json_decode(file_get_contents('php://input'), true) ?? [];

$conn = getConnection();

function respond($data, $code = 200)
{
    http_response_code($code);
    echo json_encode($data, JSON_UNESCAPED_UNICODE);
    exit();
}

// =====================================================
// ROUTING
// =====================================================
switch ($resource) {

    // ---------- USERS ----------
    case 'users':
        if ($method === 'GET') {
            if ($param) {
                // GET /users/{username}
                $stmt = $conn->prepare('SELECT * FROM users WHERE username = ?');
                $stmt->bind_param('s', $param);
                $stmt->execute();
                $row = $stmt->get_result()->fetch_assoc();
                if (!$row)
                    respond(['error' => 'User not found'], 404);
                respond($row);
            } else {
                // GET /users
                $result = $conn->query('SELECT username, phone, email, gender, role, created_at FROM users ORDER BY created_at DESC');
                $users = [];
                while ($row = $result->fetch_assoc())
                    $users[] = $row;
                respond($users);
            }
        }
        if ($method === 'POST') {
            // POST /users - đăng ký/lưu user
            $stmt = $conn->prepare('INSERT INTO users (username, password, phone, email, gender, role) VALUES (?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE password=VALUES(password), phone=VALUES(phone), email=VALUES(email), gender=VALUES(gender), role=VALUES(role)');
            $stmt->bind_param('ssssss', $body['username'], $body['password'], $body['phone'], $body['email'], $body['gender'], $body['role']);
            $stmt->execute();
            respond(['success' => true]);
        }
        if ($method === 'DELETE' && $param) {
            // DELETE /users/{username}
            $stmt = $conn->prepare('DELETE FROM users WHERE username = ?');
            $stmt->bind_param('s', $param);
            $stmt->execute();
            respond(['success' => true, 'deleted' => $stmt->affected_rows]);
        }
        respond(['error' => 'Method not allowed'], 405);

    // ---------- TRANSACTIONS ----------
    case 'transactions':
        if ($method === 'GET') {
            if ($param) {
                // GET /transactions/{username}
                $stmt = $conn->prepare('SELECT * FROM transactions WHERE username = ? ORDER BY date DESC');
                $stmt->bind_param('s', $param);
                $stmt->execute();
                $result = $stmt->get_result();
                $txs = [];
                while ($row = $result->fetch_assoc())
                    $txs[] = $row;
                respond($txs);
            } else {
                // GET /transactions - tất cả (admin)
                $result = $conn->query('SELECT t.*, u.username FROM transactions t JOIN users u ON t.username = u.username ORDER BY t.date DESC LIMIT 500');
                $txs = [];
                while ($row = $result->fetch_assoc())
                    $txs[] = $row;
                respond($txs);
            }
        }
        if ($method === 'POST') {
            // POST /transactions - lưu batch cho 1 user
            $username = $body['username'] ?? '';
            $txList = $body['transactions'] ?? [];
            // Xóa giao dịch cũ của user rồi insert mới
            $stmt = $conn->prepare('DELETE FROM transactions WHERE username = ?');
            $stmt->bind_param('s', $username);
            $stmt->execute();
            foreach ($txList as $tx) {
                $stmt2 = $conn->prepare('INSERT INTO transactions (id, username, title, amount, category, date, type, color) VALUES (?, ?, ?, ?, ?, ?, ?, ?)');
                $stmt2->bind_param('sssdssss', $tx['id'], $username, $tx['title'], $tx['amount'], $tx['category'], $tx['date'], $tx['type'], $tx['color']);
                $stmt2->execute();
            }
            respond(['success' => true, 'saved' => count($txList)]);
        }
        if ($method === 'PUT' && $param) {
            // PUT /transactions/{id} - sửa 1 giao dịch
            $stmt = $conn->prepare('UPDATE transactions SET title=?, amount=?, category=?, date=?, type=?, color=? WHERE id=?');
            $stmt->bind_param('sdsssss', $body['title'], $body['amount'], $body['category'], $body['date'], $body['type'], $body['color'], $param);
            $stmt->execute();
            respond(['success' => true]);
        }
        if ($method === 'DELETE' && $param) {
            // DELETE /transactions/{id}
            $stmt = $conn->prepare('DELETE FROM transactions WHERE id = ?');
            $stmt->bind_param('s', $param);
            $stmt->execute();
            respond(['success' => true]);
        }
        respond(['error' => 'Method not allowed'], 405);

    // ---------- NOTIFICATIONS ----------
    case 'notifications':
        if ($method === 'GET' && $param) {
            // GET /notifications/{username}
            $stmt = $conn->prepare('SELECT * FROM notifications WHERE toUsername = ? ORDER BY createdAt DESC');
            $stmt->bind_param('s', $param);
            $stmt->execute();
            $notifs = [];
            $result = $stmt->get_result();
            while ($row = $result->fetch_assoc())
                $notifs[] = $row;
            respond($notifs);
        }
        if ($method === 'GET') {
            // GET /notifications - tất cả (admin)
            $result = $conn->query('SELECT * FROM notifications ORDER BY createdAt DESC');
            $notifs = [];
            while ($row = $result->fetch_assoc())
                $notifs[] = $row;
            respond($notifs);
        }
        if ($method === 'POST') {
            // POST /notifications - gửi thông báo
            $stmt = $conn->prepare('INSERT INTO notifications (id, fromAdmin, toUsername, title, message, createdAt, isRead) VALUES (?, ?, ?, ?, ?, ?, 0)');
            $stmt->bind_param('ssssss', $body['id'], $body['fromAdmin'], $body['toUsername'], $body['title'], $body['message'], $body['createdAt']);
            $stmt->execute();
            respond(['success' => true]);
        }
        if ($method === 'PUT' && $param) {
            // PUT /notifications/{id} - đánh dấu đã đọc
            $stmt = $conn->prepare('UPDATE notifications SET isRead = 1 WHERE id = ?');
            $stmt->bind_param('s', $param);
            $stmt->execute();
            respond(['success' => true]);
        }
        if ($method === 'DELETE' && $param) {
            // DELETE /notifications/{id}
            $stmt = $conn->prepare('DELETE FROM notifications WHERE id = ?');
            $stmt->bind_param('s', $param);
            $stmt->execute();
            respond(['success' => true]);
        }
        respond(['error' => 'Method not allowed'], 405);

    // ---------- STATS (admin dashboard) ----------
    case 'stats':
        $userCount = $conn->query('SELECT COUNT(*) as c FROM users WHERE role != "admin"')->fetch_assoc()['c'];
        $income = $conn->query('SELECT COALESCE(SUM(amount), 0) as s FROM transactions WHERE type = "income"')->fetch_assoc()['s'];
        $expense = $conn->query('SELECT COALESCE(SUM(amount), 0) as s FROM transactions WHERE type = "expense"')->fetch_assoc()['s'];
        $txCount = $conn->query('SELECT COUNT(*) as c FROM transactions')->fetch_assoc()['c'];
        respond([
            'userCount' => (int) $userCount,
            'totalIncome' => (float) $income,
            'totalExpense' => (float) $expense,
            'txCount' => (int) $txCount,
            'balance' => (float) $income - (float) $expense,
        ]);

    // ---------- DEFAULT ----------
    default:
        respond([
            'api' => 'Expense Manager API v1.0',
            'status' => 'running',
            'endpoints' => [
                'GET    /users',
                'GET    /users/{username}',
                'POST   /users',
                'DELETE /users/{username}',
                'GET    /transactions',
                'GET    /transactions/{username}',
                'POST   /transactions',
                'PUT    /transactions/{id}',
                'DELETE /transactions/{id}',
                'GET    /notifications',
                'GET    /notifications/{username}',
                'POST   /notifications',
                'PUT    /notifications/{id}',
                'DELETE /notifications/{id}',
                'GET    /stats',
            ]
        ]);
}

$conn->close();
