from django.contrib import admin
from .models import AppUser, MoneyTransaction, AppNotification

@admin.register(AppUser)
class AppUserAdmin(admin.ModelAdmin):
    list_display = ('username', 'email', 'phone', 'gender', 'role', 'created_at')
    list_filter = ('role', 'gender')
    search_fields = ('username', 'email', 'phone')
    ordering = ('-created_at',)


@admin.register(MoneyTransaction)
class MoneyTransactionAdmin(admin.ModelAdmin):
    list_display = ('id', 'user', 'title', 'amount', 'category', 'type', 'date')
    list_filter = ('type', 'category', 'date')
    search_fields = ('title', 'user__username', 'category')
    ordering = ('-date',)


@admin.register(AppNotification)
class AppNotificationAdmin(admin.ModelAdmin):
    list_display = ('id', 'from_admin', 'to_user', 'title', 'is_read', 'created_at')
    list_filter = ('is_read', 'created_at')
    search_fields = ('title', 'message', 'to_user__username')
    ordering = ('-created_at',)
