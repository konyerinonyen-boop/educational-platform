<?php
namespace App\Http\Resources\Api\V1;
use Illuminate\Http\Request; use Illuminate\Http\Resources\Json\JsonResource;
class TutorialResource extends JsonResource { public function toArray(Request $request): array { return ['id'=>$this->id,'name'=>$this->name,'slug'=>$this->slug,'description'=>$this->description,'contact_email'=>$this->contact_email,'contact_phone'=>$this->contact_phone,'address'=>$this->address,'status'=>$this->status,'joining_policy'=>$this->joining_policy,'members_count'=>$this->when(isset($this->active_memberships_count),fn()=>(int)$this->active_memberships_count),'owner'=>$this->whenLoaded('owner',fn()=>['id'=>$this->owner->id,'name'=>$this->owner->name]),'created_at'=>$this->created_at?->toISOString(),'updated_at'=>$this->updated_at?->toISOString()]; } }
