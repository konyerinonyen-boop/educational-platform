@extends('emails.layouts.master')

@section('content')

<p style="margin:0 0 12px; color:#1769D2; font-size:12px; font-weight:700; letter-spacing:1px; text-transform:uppercase;">
    ACCOUNT SECURITY
</p>

<h2 style="margin:0 0 18px; color:#18385F; font-size:26px; line-height:34px; font-weight:700;">
    Reset your password
</h2>

<p style="margin:0 0 16px; color:#475569; font-size:15px; line-height:25px;">
    Hello {{ $userName }},
</p>

<p style="margin:0 0 24px; color:#475569; font-size:15px; line-height:25px;">
    We received a request to reset the password associated with your Educational Platform account.
    You can create a new password using the button below.
</p>

<table role="presentation" cellpadding="0" cellspacing="0" border="0" style="margin:0 0 25px;">
    <tr>
        <td align="center" bgcolor="#1769D2" style="border-radius:8px;">
            <a href="{{ $actionUrl }}"
               style="display:inline-block; padding:15px 28px; color:#FFFFFF; font-size:14px; font-weight:700; text-decoration:none; border-radius:8px;">
                Reset my password
            </a>
        </td>
    </tr>
</table>

<p style="margin:0 0 10px; color:#64748B; font-size:13px; line-height:21px;">
    This password-reset link expires in {{ $expiresIn }} minutes.
</p>

<div style="margin:24px 0; padding:17px; background-color:#FFF8ED; border-left:3px solid #E9A23B; border-radius:5px;">
    <p style="margin:0; color:#79521D; font-size:13px; line-height:21px;">
        <strong>Security notice:</strong> If you did not request a password reset, ignore this email. Your current password will remain unchanged.
    </p>
</div>

<p style="margin:0 0 8px; color:#64748B; font-size:12px; line-height:20px;">
    If the button doesn't work, copy and paste this link into your browser:
</p>

<p style="margin:0; word-break:break-all; font-size:12px; line-height:20px;">
    <a href="{{ $actionUrl }}" style="color:#1769D2; text-decoration:underline;">
        {{ $actionUrl }}
    </a>
</p>

<p style="margin:28px 0 0; color:#475569; font-size:14px; line-height:22px;">
    Regards,<br>
    <strong style="color:#18385F;">The {{ config('app.name', 'Educational Platform') }} Team</strong>
</p>

@endsection
