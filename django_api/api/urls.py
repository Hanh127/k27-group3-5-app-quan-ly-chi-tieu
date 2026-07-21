from django.urls import path
from . import views

urlpatterns = [
    # Users
    path('users/', views.user_list_create, name='user_list_create'),
    path('users/<str:username>/', views.user_detail_delete, name='user_detail_delete'),

    # Transactions
    path('transactions/', views.transaction_list_create, name='transaction_list_all'),
    path('transactions/<str:username>/', views.transaction_list_create, name='transaction_list_user'),
    path('transactions/detail/<str:pk>/', views.transaction_detail, name='transaction_detail'),

    # Notifications
    path('notifications/', views.notification_list_create, name='notification_list_all'),
    path('notifications/<str:username>/', views.notification_list_create, name='notification_list_user'),
    path('notifications/detail/<str:pk>/', views.notification_detail, name='notification_detail'),

    # Stats
    path('stats/', views.stats_summary, name='stats_summary'),
]
