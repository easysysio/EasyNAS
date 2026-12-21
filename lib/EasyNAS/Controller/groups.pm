package EasyNAS::Controller::Groups;
use lib '.';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;


my $msg;
my $result;
my $addon = get_addon_info("groups");
my %TEXT=get_lang_text($addon->{'name'});

sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
  }
  my $action=$self->param('action'); 
  $msg="";
  $result="";
  $self->stash( addon => $addon,
                TEXT =>\%TEXT);

 ##### creategroup #####
 if (defined $action && $action eq "creategroup") {
  creategroup($self);
 }

 ##### adddomaingroup #####
 if (defined $action && $action eq "adddomaingroup") {
  adddomaingroup($self);
 }

 ##### deletegroup #####
 if (defined $action && $action eq "deletegroup") {
  deletegroup($self);
 }


 ##### creategroupmenu #####
  if (defined $action && $action eq "creategroupmenu") {
   $self->stash(joined => directory_joined());
   $self->render(template => 'easynas/groups_create');
   return;
  }
 

 ##### menu #####
 
  my %groups=groups_info();
  $self->stash(groups =>\%groups);
  $self->stash(result => $result);
  $self->stash(msg => $msg);
  $self->render(template => 'easynas/groups');
}


##### creategroup #####
sub creategroup($self) {
 my $group=$self->param("group");
 my ($ok,$out)=root_do('group','add',$group // "");
 write_log("groups","ERROR","group not added: $out") unless $ok;
 if (!$ok)
  {
   $result="fail";
   $msg=$TEXT{'groups_failed_to_add'};
  }
  else
  {
   $result="success";
   $msg=$TEXT{'groups_added'};
  }
  return;
}


##### adddomaingroup #####
# An existing domain group, added to EasyNAS: it can then own volumes and
# shares. "LAB\staff" is taken as "staff".
sub adddomaingroup($self) {
 my $name=$self->param("domain_group") // "";
 $name =~ s/^\s+|\s+$//g;
 $name =~ s/^[^\\]*\\//;
 if (!directory_joined())
  {
   $result="fail";
   $msg=$TEXT{'users_not_joined'};
   return;
  }
 if ($name !~ /^[A-Za-z0-9_][A-Za-z0-9_.-]{0,63}$/)
  {
   $result="fail";
   $msg=$TEXT{'groups_bad_domain_name'};
   return;
  }
 my ($ok,$out)=root_do('directory','add','group',$name);
 if (!$ok)
  {
   write_log("groups","ERROR","domain group $name not added: $out");
   $result="fail";
   $msg=$out =~ /the domain has no group/ ? sprintf($TEXT{'groups_domain_not_found'},$name)
      : $out =~ /a local group is named/ ? sprintf($TEXT{'groups_domain_local_clash'},$name)
      : $out =~ /added already/ ? sprintf($TEXT{'users_domain_added_already'},$name)
      : $TEXT{'groups_failed_to_add'};
   return;
  }
 my ($real)=$out =~ /^name=(\S+)$/m;
 $real //= $name;
 write_log("groups","INFO","domain group $real added");
 $result="success";
 $msg=sprintf($TEXT{'groups_domain_added'},$real);
 return;
}


sub deletegroup($self) {
 my $group=$self->param("group");
 my %groups=groups_info();
 # A domain group: off EasyNAS only (the domain keeps it).
 if (defined $group && $groups{$group} && ($groups{$group}[2] // 'local') ne 'local')
  {
   my ($ok,$out)=root_do('directory','remove','group',$groups{$group}[0]);
   write_log("groups","ERROR","domain group $group not removed: $out") unless $ok;
   ($result,$msg)=$ok ? ("success",$TEXT{'groups_domain_removed'}) : ("fail",$TEXT{'groups_failed_to_delete'});
   write_log("groups","INFO","domain group $group removed from EasyNAS") if $ok;
   return;
  }
 my ($ok,$out)=root_do('group','delete',$group // "");
 write_log("groups","ERROR","group not deleted: $out") unless $ok;
 if (!$ok)
  {
   $result="fail";
   $msg=$TEXT{'groups_failed_to_delete'};
  }
  else
  {
   $result="success";
   $msg=$TEXT{'groups_deleted'};
  }
  return;
}


1;
