#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Generate a receipt-emitting derivative of the source-locked original.
use strict;use warnings;use Digest::SHA qw(sha256_hex);
die "usage: instrument.pl ORIGINAL" unless @ARGV==1;
open my $f,'<:raw',$ARGV[0] or die $!;local $/;my $s=<$f>;
die "source hash mismatch" unless sha256_hex($s) eq "65a3ad6a855ca01fbd7ad3b6b1d1847bb6b46c9e27af4a455d38700ece930fc1";
sub once {my($old,$new)=@_;my $n=($s=~s/\Q$old\E/$new/g);die "instrumentation target count $n" unless $n==1}
once('long long scanned=0,certified=0,triggered=0,paired=0,selected=0;',q{
        std::ofstream receipt(std::string(argv[5])+".receipts.tsv");
        if(!receipt)throw std::runtime_error("receipts not writable");
        receipt<<"entry\trun\tlumi\tevent\tcertified\ttrigger\tpassing_photons\tmass_GeV\tresult\n"<<std::fixed<<std::setprecision(12);
        long long scanned=0,certified=0,triggered=0,paired=0,selected=0;
});
once('if(data&&!good(cert,*run,*lumi))continue;',q{
            auto log=[&](const std::string& c,const std::string& t,const std::string& n,const std::string& m,const char* status){
                receipt<<reader.GetCurrentEntry()<<'\t'<<*run<<'\t'<<*lumi<<'\t'<<*event<<'\t'<<c<<'\t'<<t<<'\t'<<n<<'\t'<<m<<'\t'<<status<<'\n';
            };
            if(data&&!good(cert,*run,*lumi)){log("0","NA","NA","NA","LUMI_REJECT");continue;}
});
once('if(!*trigger)continue;',q{if(!*trigger){log("1","0","NA","NA","TRIGGER_REJECT");continue;}});
once('if(idx.size()<2)continue;',q{if(idx.size()<2){log("1","1",std::to_string(idx.size()),"NA","PAIR_REJECT");continue;}});
once('if(!std::isfinite(mass)||mass<150||mass>=500)continue;',q{
            std::ostringstream massText;
            if(std::isfinite(mass))massText<<std::fixed<<std::setprecision(12)<<mass;
            else massText<<"NA";
            if(!std::isfinite(mass)||mass<150||mass>=500){log("1","1",std::to_string(idx.size()),massText.str(),"MASS_REJECT");continue;}
});
once('++selected;',q{++selected;log("1","1",std::to_string(idx.size()),massText.str(),"SELECTED");});
once('if(!out)throw std::runtime_error("event output write failed");',q{receipt.flush();if(!receipt)throw std::runtime_error("receipt write failed");if(!out)throw std::runtime_error("event output write failed");});
once('#include <string>','#include <string>'.chr(10).'#include <sstream>');
print $s;
