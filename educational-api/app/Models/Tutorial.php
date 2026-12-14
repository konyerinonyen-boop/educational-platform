<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
class Tutorial extends Model {
 protected $fillable=['owner_user_id','name','slug','description','contact_email','contact_phone','address','status','joining_policy'];
 public function owner(): BelongsTo { return $this->belongsTo(User::class,'owner_user_id'); }
 public function memberships(): HasMany { return $this->hasMany(TutorialMembership::class); }
 public function invitations(): HasMany { return $this->hasMany(TutorialInvitation::class); }
 public function activeMemberships(): HasMany { return $this->memberships()->where('status','active'); }
 public function studentMemberships(): HasMany { return $this->memberships()->where('role','student'); }
 public function pendingMemberships(): HasMany { return $this->memberships()->where('status','pending'); }
}
