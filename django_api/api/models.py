from django.db import models

class AppUser(models.Model):
    GENDER_CHOICES = [
        ('femaleLight', 'Nữ - Sáng'),
        ('femaleDark', 'Nữ - Tối'),
        ('maleLight', 'Nam - Sáng'),
        ('maleDark', 'Nam - Tối'),
    ]

    ROLE_CHOICES = [
        ('user', 'Người dùng'),
        ('admin', 'Quản trị viên'),
    ]

    username = models.CharField(max_length=100, primary_key=True, verbose_name='Tên đăng nhập')
    password = models.CharField(max_length=255, verbose_name='Mật khẩu')
    phone = models.CharField(max_length=20, default='', blank=True, verbose_name='Số điện thoại')
    email = models.EmailField(max_length=200, default='', blank=True, verbose_name='Email')
    gender = models.CharField(max_length=50, choices=GENDER_CHOICES, default='femaleLight', verbose_name='Giao diện / Giới tính')
    role = models.CharField(max_length=20, choices=ROLE_CHOICES, default='user', verbose_name='Vai trò')
    created_at = models.DateTimeField(auto_now_add=True, verbose_name='Ngày tạo')
    updated_at = models.DateTimeField(auto_now=True, verbose_name='Ngày cập nhật')

    class Meta:
        verbose_name = 'Người dùng'
        verbose_name_plural = 'Danh sách Người dùng'
        ordering = ['-created_at']

    def __str__(self):
        return f"{self.username} ({self.role})"


class MoneyTransaction(models.Model):
    TYPE_CHOICES = [
        ('expense', 'Chi tiêu'),
        ('income', 'Thu nhập'),
    ]

    id = models.CharField(max_length=100, primary_key=True, verbose_name='Mã giao dịch')
    user = models.ForeignKey(AppUser, on_delete=models.CASCADE, related_name='transactions', db_column='username', verbose_name='Tài khoản')
    title = models.CharField(max_length=255, verbose_name='Tiêu đề')
    amount = models.FloatField(default=0.0, verbose_name='Số tiền')
    category = models.CharField(max_length=100, default='Khác', verbose_name='Danh mục')
    date = models.DateTimeField(verbose_name='Thời gian giao dịch')
    type = models.CharField(max_length=20, choices=TYPE_CHOICES, default='expense', verbose_name='Loại giao dịch')
    color = models.CharField(max_length=50, null=True, blank=True, verbose_name='Mã màu UI')
    created_at = models.DateTimeField(auto_now_add=True, verbose_name='Tạo lúc')

    class Meta:
        verbose_name = 'Giao dịch Chi tiêu'
        verbose_name_plural = 'Danh sách Giao dịch'
        ordering = ['-date']

    def __str__(self):
        return f"{self.title} - {self.amount} ({self.user.username})"


class AppNotification(models.Model):
    id = models.CharField(max_length=100, primary_key=True, verbose_name='Mã thông báo')
    from_admin = models.CharField(max_length=100, default='admin', verbose_name='Từ Admin')
    to_user = models.ForeignKey(AppUser, on_delete=models.CASCADE, related_name='notifications', db_column='toUsername', verbose_name='Gửi đến')
    title = models.CharField(max_length=255, verbose_name='Tiêu đề')
    message = models.TextField(verbose_name='Nội dung')
    created_at = models.DateTimeField(verbose_name='Thời gian gửi')
    is_read = models.BooleanField(default=False, verbose_name='Đã đọc')

    class Meta:
        verbose_name = 'Thông báo'
        verbose_name_plural = 'Danh sách Thông báo'
        ordering = ['-created_at']

    def __str__(self):
        return f"Thông báo tới {self.to_user.username}: {self.title}"
