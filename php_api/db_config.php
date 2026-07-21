<?php
// Cấu hình kết nối MySQL - chỉnh theo môi trường của bạn
define('DB_HOST', 'localhost');
define('DB_PORT', '3306');
define('DB_NAME', 'quan_ly_chi_tieu');
define('DB_USER', 'root');   // thay bằng user MySQL của bạn
define('DB_PASS', '');        // thay bằng password MySQL của bạn

function getConnection() {
    $conn = new mysqli(DB_HOST, DB_USER, DB_PASS, DB_NAME, DB_PORT);
    if ($conn->connect_error) {
        http_response_code(500);
        die(json_encode(['error' => 'Kết nối DB thất bại: ' . $conn->connect_error]));
    }
    $conn->set_charset('utf8mb4');
    return $conn;
}
