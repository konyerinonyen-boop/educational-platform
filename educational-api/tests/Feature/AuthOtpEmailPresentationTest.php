<?php

namespace Tests\Feature;

use Tests\TestCase;

class AuthOtpEmailPresentationTest extends TestCase
{
    public function test_copy_code_page_loads_successfully(): void
    {
        $this->get(route('auth.otp.copy'))
            ->assertOk()
            ->assertSee('Copy your AXORA code')
            ->assertSee('copyCodeButton');
    }

    public function test_otp_email_template_renders_axora_copy_button_and_code(): void
    {
        $copyCodeUrl = route('auth.otp.copy').'#code=123456';

        $this->view('emails.otp', [
            'name' => 'Ada',
            'code' => '123456',
            'copyCodeUrl' => $copyCodeUrl,
            'isVerification' => true,
        ])
            ->assertSee('AXORA')
            ->assertSee('Verify your email address')
            ->assertSee('123456')
            ->assertSee('Open copy-code page')
            ->assertSee($copyCodeUrl, false);
    }
}
