<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta name="color-scheme" content="light">
    <meta name="supported-color-schemes" content="light">
    <title>AXORA Security Code</title>
</head>

<body style="margin:0;padding:0;background-color:#f3f6fb;font-family:Arial,Helvetica,sans-serif;color:#172033;">

    <div style="display:none;max-height:0;overflow:hidden;opacity:0;color:transparent;">
        Your AXORA security code is ready. It expires in 10 minutes.
    </div>

    <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0"
           style="background-color:#f3f6fb;padding:36px 12px;">

        <tr>
            <td align="center">

                <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0"
                       style="max-width:580px;background-color:#ffffff;border-radius:20px;overflow:hidden;">

                    <!-- Header -->
                    <tr>
                        <td align="center" style="background-color:#155eef;padding:32px 24px 30px;">

                            <div style="font-size:30px;line-height:36px;font-weight:800;letter-spacing:3px;color:#ffffff;">
                                AXORA
                            </div>

                            <div style="font-size:11px;line-height:18px;color:#dbeafe;margin-top:8px;letter-spacing:2px;">
                                LEARN&nbsp; · &nbsp;CONNECT&nbsp; · &nbsp;GROW
                            </div>

                        </td>
                    </tr>

                    <!-- Email Content -->
                    <tr>
                        <td style="padding:38px 34px 34px;">

                            <p style="margin:0 0 10px;font-size:13px;line-height:20px;font-weight:700;letter-spacing:1.5px;text-transform:uppercase;color:#155eef;">
                                Account security
                            </p>

                            <h1 style="margin:0 0 16px;font-size:25px;line-height:32px;font-weight:750;color:#14213d;">
                                {{ $isVerification ? 'Verify your email address' : 'Reset your password' }}
                            </h1>

                            <p style="margin:0 0 12px;font-size:15px;line-height:25px;color:#536078;">
                                Hello {{ $name }},
                            </p>

                            <p style="margin:0 0 26px;font-size:15px;line-height:25px;color:#536078;">
                                {{ $isVerification
                                    ? 'Use the security code below in AXORA to verify your email address and finish setting up your account.'
                                    : 'Use the security code below in AXORA to continue resetting your password.' }}
                            </p>

                            <!-- OTP Code -->
                            <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0"
                                   style="background-color:#f1f5ff;border:1px solid #d9e4ff;border-radius:16px;">

                                <tr>
                                    <td align="center" style="padding:28px 12px;">

                                        <div style="margin-bottom:14px;font-size:11px;line-height:17px;font-weight:700;letter-spacing:2px;color:#64748b;">
                                            YOUR SIX-DIGIT SECURITY CODE
                                        </div>

                                        <div style="display:inline-block;padding:15px 22px;background-color:#ffffff;border:1px solid #d9e4ff;border-radius:12px;font-size:34px;line-height:42px;font-weight:800;letter-spacing:8px;color:#155eef;font-family:Arial,Helvetica,sans-serif;">
                                            {{ $code }}
                                        </div>

                                        <div style="margin-top:16px;font-size:12px;line-height:19px;color:#64748b;">
                                            Select and copy the code above, then return to AXORA.
                                        </div>

                                    </td>
                                </tr>

                            </table>

                            <!-- Instructions -->
                            <div style="margin-top:26px;padding:18px 20px;background-color:#f8fafc;border-radius:12px;">

                                <p style="margin:0 0 10px;font-size:13px;line-height:21px;font-weight:700;color:#14213d;">
                                    How to use your code
                                </p>

                                <p style="margin:0;font-size:13px;line-height:22px;color:#536078;">
                                    1. Copy the six-digit code above.<br>
                                    2. Return to the AXORA application.<br>
                                    3. Enter the code in the six verification boxes.
                                </p>

                            </div>

                            <!-- Security Notice -->
                            <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0"
                                   style="margin-top:28px;">

                                <tr>
                                    <td style="border-top:1px solid #e8edf5;padding-top:20px;">

                                        <p style="margin:0 0 10px;font-size:13px;line-height:21px;color:#536078;">
                                            <strong>This code expires in 10 minutes</strong> and can only be used once.
                                        </p>

                                        <p style="margin:0;font-size:13px;line-height:21px;color:#536078;">
                                            If you did not request this, you can safely ignore this email. Your account will remain unchanged.
                                        </p>

                                    </td>
                                </tr>

                            </table>

                            <!-- Footer -->
                            <p style="margin:28px 0 0;font-size:11px;line-height:18px;color:#94a3b8;text-align:center;">
                                This is an automated security email from AXORA. Please do not reply.
                            </p>

                        </td>
                    </tr>

                </table>

                <p style="margin:20px 0 0;font-size:11px;line-height:18px;color:#94a3b8;text-align:center;">
                    © {{ date('Y') }} AXORA. All rights reserved.
                </p>

            </td>
        </tr>

    </table>

</body>
</html>
