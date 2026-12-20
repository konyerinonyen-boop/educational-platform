@php
    $isVerification = $isVerification ?? false;
    $name = $name ?? 'there';
    $code = $code ?? '';
@endphp

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{{ $isVerification ? 'Verify your AXORA email' : 'AXORA password reset code' }}</title>
</head>
<body style="margin:0; padding:0; background:#f4f7fc; font-family:Arial,Helvetica,sans-serif; color:#172033;">

<table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background:#f4f7fc; padding:35px 12px;">
    <tr>
        <td align="center">

            <table role="presentation" width="100%" cellspacing="0" cellpadding="0"
                   style="max-width:520px; background:#ffffff; border-radius:16px; overflow:hidden;">

                <tr>
                    <td style="background:#155eef; padding:27px 30px; text-align:center;">
                        <h1 style="margin:0; color:#ffffff; font-size:27px; letter-spacing:1px;">
                            AXORA
                        </h1>
                        <p style="margin:8px 0 0; color:#e8efff; font-size:13px;">
                            Learn. Connect. Grow.
                        </p>
                    </td>
                </tr>

                <tr>
                    <td style="padding:35px 30px 20px;">
                        <h2 style="margin:0 0 16px; font-size:21px; color:#172033;">
                            {{ $isVerification ? 'Verify your email address' : 'Password reset request' }}
                        </h2>

                        <p style="font-size:15px; line-height:1.7; color:#526078; margin:0 0 15px;">
                            Hello {{ $name }},
                        </p>

                        <p style="font-size:15px; line-height:1.7; color:#526078; margin:0;">
                            {{ $isVerification
                                ? 'Use the verification code below to confirm your AXORA email address.'
                                : 'Use the code below to continue resetting your AXORA password.' }}
                        </p>
                    </td>
                </tr>

                <tr>
                    <td align="center" style="padding:15px 30px 25px;">
                        <div style="background:#f0f5ff; border:1px solid #d8e5ff; border-radius:12px; padding:22px 15px;">
                            <p style="margin:0 0 10px; font-size:12px; color:#66758f; letter-spacing:1.5px;">
                                YOUR SIX-DIGIT CODE
                            </p>

                            <div style="font-size:34px; font-weight:700; letter-spacing:9px; color:#155eef;">
                                {{ $code }}
                            </div>
                        </div>
                    </td>
                </tr>

                <tr>
                    <td style="padding:0 30px 30px;">
                        <p style="font-size:14px; line-height:1.7; color:#526078; margin:0 0 12px;">
                            Enter this code in the AXORA app to continue.
                        </p>

                        <p style="font-size:14px; line-height:1.7; color:#526078; margin:0 0 12px;">
                            This code expires in <strong>10 minutes</strong> and can only be used once.
                        </p>

                        <p style="font-size:14px; line-height:1.7; color:#526078; margin:0;">
                            If you did not request this code, you can safely ignore this email.
                        </p>
                    </td>
                </tr>

                <tr>
                    <td style="background:#f8faff; padding:20px 30px; text-align:center; border-top:1px solid #edf1f7;">
                        <p style="margin:0; font-size:12px; color:#8792a5;">
                            © {{ date('Y') }} AXORA. All rights reserved.
                        </p>
                        <p style="margin:7px 0 0; font-size:12px; color:#8792a5;">
                            This is an automated security email. Please do not reply.
                        </p>
                    </td>
                </tr>

            </table>

        </td>
    </tr>
</table>

</body>
</html>
