from rest_framework import serializers
from .models import AppUser, MoneyTransaction, AppNotification

class AppUserSerializer(serializers.ModelSerializer):
    class Meta:
        model = AppUser
        fields = ['username', 'password', 'phone', 'email', 'gender', 'role', 'created_at', 'updated_at']


class MoneyTransactionSerializer(serializers.ModelSerializer):
    username = serializers.CharField(source='user.username', read_only=True)

    class Meta:
        model = MoneyTransaction
        fields = ['id', 'username', 'title', 'amount', 'category', 'date', 'type', 'color', 'created_at']

    def to_representation(self, instance):
        ret = super().to_representation(instance)
        # Iso string format for date
        if instance.date:
            ret['date'] = instance.date.isoformat()
        return ret


class AppNotificationSerializer(serializers.ModelSerializer):
    fromAdmin = serializers.CharField(source='from_admin')
    toUsername = serializers.CharField(source='to_user.username')
    createdAt = serializers.DateTimeField(source='created_at')
    isRead = serializers.BooleanField(source='is_read')

    class Meta:
        model = AppNotification
        fields = ['id', 'fromAdmin', 'toUsername', 'title', 'message', 'createdAt', 'isRead']

    def to_representation(self, instance):
        ret = super().to_representation(instance)
        if instance.created_at:
            ret['createdAt'] = instance.created_at.isoformat()
        return ret
