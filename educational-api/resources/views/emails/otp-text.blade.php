
@php
    $name = $name ?? 'there';
    $code = $code ?? '';
    $isVerification = $isVerification ?? false;
@endphp

Hello {{ $name }},

@if ($isVerification)
Your AXORA email verification code is:
@else
Your AXORA password reset code is:
@endif

{{ $code }}

This code expires in 10 minutes.

For your security:
- Do not share this code with anyone.
- AXORA staff will never ask you for this code.
- If you did not request this code, you can ignore this email.

Regards,
The AXORA Team
