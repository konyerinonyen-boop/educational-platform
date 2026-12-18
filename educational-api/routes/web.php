<?php

use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('welcome');
});

Route::view('/auth/copy-code', 'auth.copy-code')
    ->name('auth.otp.copy');
