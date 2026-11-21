require 'spec_helper'

describe 'heat::api' do

  let :pre_condition do
    <<-EOS
    include apache
    class { 'heat::keystone::authtoken':
       password => 'a_big_secret',
    }
EOS
  end

  shared_examples_for 'heat-api' do
    let :params do
      {
        :service_name => 'apache',
      }
    end

    it { is_expected.to contain_class('heat') }
    it { is_expected.to contain_class('heat::params') }
    it { is_expected.to contain_class('heat::policy') }

    it 'installs heat-api package' do
      is_expected.to contain_package('heat-api').with(
        :ensure => 'present',
        :name   => platform_params[:api_package_name],
        :tag    => ['openstack', 'heat-package'],
      )
    end
  end

  shared_examples_for 'heat-api with standalone service' do
    let :params do
      {}
    end

    [{:enabled => true}, {:enabled => false}].each do |param_hash|
      context "when service should be #{param_hash[:enabled] ? 'enabled' : 'disabled'}" do
        before do
          params.merge!(param_hash)
        end

        it 'configures heat-api service' do
          is_expected.to contain_service('heat-api').with(
            :ensure     => params[:enabled] ? 'running' : 'stopped',
            :name       => platform_params[:api_service_name],
            :enable     => params[:enabled],
            :hasstatus  => true,
            :hasrestart => true,
            :tag        => 'heat-service',
          )
          is_expected.to contain_service('heat-api').that_subscribes_to(nil)
        end
      end
    end

    context 'with disabled service managing' do
      before do
        params.merge!({
          :manage_service => false,
          :enabled        => false
        })
      end

      it 'does not configure heat-api service' do
        is_expected.to_not contain_service('heat-api')
      end
    end

    context 'when running heat-api in wsgi' do
      before do
        params.merge!({ :service_name => 'httpd' })
      end

      it 'configures heat-api service with Apache' do
        is_expected.to contain_service('heat-api').with(
          :ensure => 'stopped',
          :name   => platform_params[:api_service_name],
          :enable => false,
          :tag    => 'heat-service',
        )
      end
    end
  end

  on_supported_os({
    :supported_os   => OSDefaults.get_supported_os
  }).each do |os,facts|
    context "on #{os}" do
      let (:facts) do
        facts.merge!(OSDefaults.get_facts())
      end

      let :platform_params do
        case facts[:os]['family']
        when 'Debian'
          if facts[:os]['name'] == 'Ubuntu'
            { :api_package_name => 'heat-api' }
          else
            { :api_package_name => 'heat-api',
              :api_service_name => 'heat-api' }
          end
        when 'RedHat'
          { :api_package_name => 'openstack-heat-api' }
        end
      end

      if facts[:os]['family'] == 'Debian' and facts[:os]['name'] != 'Ubuntu'
        it_behaves_like 'heat-api with standalone service'
      end
      it_behaves_like 'heat-api'
    end
  end

end
