<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>AXORA Security Code</title>
</head>
<body style="margin:0;padding:0;background:#f3f6fb;font-family:Arial,Helvetica,sans-serif;color:#172033;">

<table role="presentation" width="100%" cellspacing="0" cellpadding="0"
       style="background:#f3f6fb;padding:36px 12px;">
    <tr>
        <td align="center">
            <table role="presentation" width="100%" cellspacing="0" cellpadding="0"
                   style="max-width:560px;background:#ffffff;border-radius:18px;overflow:hidden;">

                <tr>
                    <td style="background:#155eef;padding:28px 36px;text-align:center;">
                        <div style="font-size:28px;font-weight:800;letter-spacing:2px;color:#ffffff;">
                            AXORA
                        </div>
                        <div style="font-size:12px;color:#dbeafe;margin-top:7px;letter-spacing:1px;">
                            LEARN · CONNECT · GROW
                        </div>
                    </td>
                </tr>

                <tr>
                    <td style="padding:36px;">
                        <h1 style="font-size:23px;margin:0 0 16px;color:#172033;">
                            {{ $isVerification ? 'Verify your email address' : 'Reset your password' }}
                        </h1>

                        <p style="font-size:15px;line-height:1.7;color:#536078;margin:0 0 12px;">
                            Hello {{ $name }},
                        </p>

                        <p style="font-size:15px;line-height:1.7;color:#536078;margin:0 0 26px;">
                            {{ $isVerification
                                ? 'Use the verification code below to confirm your AXORA email address.'
                                : 'Use the code below to securely reset your AXORA password.' }}
                        </p>

                        <div style="background:#f1f5ff;border:1px solid #d9e4ff;border-radius:14px;padding:25px 12px;text-align:center;">
                            <div style="font-size:12px;font-weight:700;color:#64748b;letter-spacing:2px;margin-bottom:12px;">
                                YOUR SIX-DIGIT CODE
                            </div>

                            <div style="font-size:34px;font-weight:800;letter-spacing:9px;color:#155eef;">
                                {{ $code }}
                            </div>

                            <p style="font-size:12px;color:#64748b;margin:16px 0 0;">
                                Select and copy this code, then paste it into AXORA.
                            </p>
                        </div>

                        <p style="font-size:14px;line-height:1.7;color:#536078;margin:25px 0 0;">
                            This code expires in <strong>10 minutes</strong> and can only be used once.
                        </p>

                        <p style="font-size:14px;line-height:1.7;color:#536078;margin:14px 0 0;">
                            If you did not make this request, you can safely ignore this email.
                        </p>

                        <div style="border-top:1px solid #e8edf5;margin-top:30px;padding-top:20px;">
                            <p style="font-size:12px;line-height:1.6;color:#94a3b8;margin:0;">
                                This is an automated security email from AXORA.
                                Please do not reply to this message.
                            </p>
                        </div>
                    </td>
                </tr>
            </table>

            <p style="font-size:11px;color:#94a3b8;margin:20px 0 0;">
                © {{ date('Y') }} AXORA. All rights reserved.
            </p>
        </td>
    </tr>
</table>

</body>
</html>