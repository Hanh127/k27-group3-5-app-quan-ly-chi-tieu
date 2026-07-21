from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework import status
from django.db.models import Sum
from django.utils import timezone
import dateutil.parser

from .models import AppUser, MoneyTransaction, AppNotification
from .serializers import AppUserSerializer, MoneyTransactionSerializer, AppNotificationSerializer


# =========================================================
# USERS API (MySQL / Django ORM)
# =========================================================
@api_view(['GET', 'POST'])
@permission_classes([AllowAny])
def user_list_create(request):
    if request.method == 'GET':
        users = AppUser.objects.all()
        serializer = AppUserSerializer(users, many=True)
        return Response(serializer.data)

    elif request.method == 'POST':
        data = request.data
        username = data.get('username')
        if not username:
            return Response({'error': 'username is required'}, status=status.HTTP_400_BAD_REQUEST)

        user, created = AppUser.objects.update_or_create(
            username=username,
            defaults={
                'password': data.get('password', ''),
                'phone': data.get('phone', ''),
                'email': data.get('email', ''),
                'gender': data.get('gender', 'femaleLight'),
                'role': data.get('role', 'user'),
            }
        )
        serializer = AppUserSerializer(user)
        return Response({'success': True, 'user': serializer.data})


@api_view(['GET', 'DELETE'])
@permission_classes([AllowAny])
def user_detail_delete(request, username):
    try:
        user = AppUser.objects.get(username=username)
    except AppUser.DoesNotExist:
        return Response({'error': 'User not found'}, status=status.HTTP_404_NOT_FOUND)

    if request.method == 'GET':
        serializer = AppUserSerializer(user)
        return Response(serializer.data)

    elif request.method == 'DELETE':
        user.delete()
        return Response({'success': True})


# =========================================================
# TRANSACTIONS API (MySQL / Django ORM)
# =========================================================
@api_view(['GET', 'POST'])
@permission_classes([AllowAny])
def transaction_list_create(request, username=None):
    if request.method == 'GET':
        if username:
            txs = MoneyTransaction.objects.filter(user__username=username)
        else:
            txs = MoneyTransaction.objects.all()[:500]
        serializer = MoneyTransactionSerializer(txs, many=True)
        return Response(serializer.data)

    elif request.method == 'POST':
        data = request.data
        req_username = data.get('username')
        tx_list = data.get('transactions', [])

        if not req_username:
            return Response({'error': 'username is required'}, status=status.HTTP_400_BAD_REQUEST)

        try:
            user = AppUser.objects.get(username=req_username)
        except AppUser.DoesNotExist:
            return Response({'error': 'User not found'}, status=status.HTTP_404_NOT_FOUND)

        # Xóa giao dịch cũ và lưu danh sách mới
        MoneyTransaction.objects.filter(user=user).delete()

        created_objs = []
        for item in tx_list:
            dt_val = item.get('date')
            parsed_date = dateutil.parser.parse(dt_val) if isinstance(dt_val, str) else timezone.now()

            tx = MoneyTransaction(
                id=item['id'],
                user=user,
                title=item.get('title', ''),
                amount=float(item.get('amount', 0.0)),
                category=item.get('category', 'Khác'),
                date=parsed_date,
                type=item.get('type', 'expense'),
                color=item.get('color'),
            )
            created_objs.append(tx)

        MoneyTransaction.objects.bulk_create(created_objs)
        return Response({'success': True, 'saved': len(created_objs)})


@api_view(['PUT', 'DELETE'])
@permission_classes([AllowAny])
def transaction_detail(request, pk):
    try:
        tx = MoneyTransaction.objects.get(id=pk)
    except MoneyTransaction.DoesNotExist:
        return Response({'error': 'Transaction not found'}, status=status.HTTP_404_NOT_FOUND)

    if request.method == 'PUT':
        data = request.data
        if 'title' in data: tx.title = data['title']
        if 'amount' in data: tx.amount = float(data['amount'])
        if 'category' in data: tx.category = data['category']
        if 'date' in data: tx.date = dateutil.parser.parse(data['date']) if isinstance(data['date'], str) else data['date']
        if 'type' in data: tx.type = data['type']
        if 'color' in data: tx.color = data['color']
        tx.save()
        return Response({'success': True})

    elif request.method == 'DELETE':
        tx.delete()
        return Response({'success': True})


# =========================================================
# NOTIFICATIONS API (MySQL / Django ORM)
# =========================================================
@api_view(['GET', 'POST'])
@permission_classes([AllowAny])
def notification_list_create(request, username=None):
    if request.method == 'GET':
        if username:
            notifs = AppNotification.objects.filter(to_user__username=username)
        else:
            notifs = AppNotification.objects.all()
        serializer = AppNotificationSerializer(notifs, many=True)
        return Response(serializer.data)

    elif request.method == 'POST':
        data = request.data
        to_username = data.get('toUsername')
        try:
            to_user = AppUser.objects.get(username=to_username)
        except AppUser.DoesNotExist:
            return Response({'error': 'Recipient user not found'}, status=status.HTTP_404_NOT_FOUND)

        dt_val = data.get('createdAt')
        parsed_dt = dateutil.parser.parse(dt_val) if isinstance(dt_val, str) else timezone.now()

        notif = AppNotification.objects.create(
            id=data['id'],
            from_admin=data.get('fromAdmin', 'admin'),
            to_user=to_user,
            title=data.get('title', ''),
            message=data.get('message', ''),
            created_at=parsed_dt,
            is_read=data.get('isRead', False)
        )
        serializer = AppNotificationSerializer(notif)
        return Response({'success': True, 'notification': serializer.data})


@api_view(['PUT', 'DELETE'])
@permission_classes([AllowAny])
def notification_detail(request, pk):
    try:
        notif = AppNotification.objects.get(id=pk)
    except AppNotification.DoesNotExist:
        return Response({'error': 'Notification not found'}, status=status.HTTP_404_NOT_FOUND)

    if request.method == 'PUT':
        notif.is_read = True
        notif.save()
        return Response({'success': True})

    elif request.method == 'DELETE':
        notif.delete()
        return Response({'success': True})


# =========================================================
# STATS API (MySQL / Django ORM)
# =========================================================
@api_view(['GET'])
@permission_classes([AllowAny])
def stats_summary(request):
    user_count = AppUser.objects.exclude(role='admin').count()
    income = MoneyTransaction.objects.filter(type='income').aggregate(s=Sum('amount'))['s'] or 0.0
    expense = MoneyTransaction.objects.filter(type='expense').aggregate(s=Sum('amount'))['s'] or 0.0
    tx_count = MoneyTransaction.objects.count()

    return Response({
        'userCount': user_count,
        'totalIncome': float(income),
        'totalExpense': float(expense),
        'txCount': tx_count,
        'balance': float(income - expense),
    })
